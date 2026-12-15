import asyncio
import threading
import unittest

from fastapi.testclient import TestClient

from saypal.app import create_app


class StubProvider:
    def __init__(self):
        self.release_metadata = threading.Event()
        self.direct_requests = 0

    def missing(self):
        return []

    async def stream_reply(self, history, context_prompt=''):
        yield 'Nice to meet you!'

    async def speak(self, text):
        return 'YXVkaW8='

    async def reply_metadata(self, **kwargs):
        while not self.release_metadata.is_set():
            await asyncio.sleep(0.01)
        return {'translations': ['很高兴认识你！'], 'correction': ''}

    async def translate_text(self, text, *, target='zh', hint_context=''):
        self.direct_requests += 1
        self.last_translation = (text, target, hint_context)
        return 'Nice to meet you!' if target == 'en' else '很高兴认识你！'


class TranslationTest(unittest.TestCase):
    def test_hint_context_is_bounded_and_never_leaks_to_other_translations(self):
        provider = StubProvider()
        with TestClient(create_app(provider)) as client:
            body = {'text': 'What about other classes?', 'hintContext': '询问其他班级的情况。'}
            self.assertEqual(client.post('/translate', json=body).status_code, 200)
            self.assertEqual(provider.last_translation, (body['text'], 'zh', body['hintContext']))
            for invalid in (['text'], 'a' * 401):
                response = client.post('/translate', json=dict(body, hintContext=invalid))
                self.assertEqual(response.status_code, 400)
            self.assertEqual(provider.direct_requests, 1)
            self.assertEqual(client.post('/translate', json={'text': 'Hello'}).status_code, 200)
            self.assertEqual(provider.last_translation, ('Hello', 'zh', ''))

    def test_pronunciation_endpoint_returns_audio_and_rejects_empty_text(self):
        with TestClient(create_app(StubProvider())) as client:
            self.assertEqual(client.post('/speak', json={'text': ' Hello '}).json(),
                             {'audio': 'YXVkaW8='})
            self.assertEqual(client.post('/speak', json={'text': ' '}).status_code, 400)

    def test_topic_instructions_are_not_shown_as_learner_transcripts(self):
        provider = StubProvider()
        provider.release_metadata.set()
        with TestClient(create_app(provider)) as client:
            with client.websocket_connect('/chat/voice') as socket:
                self.assertEqual(socket.receive_json()['type'], 'ready')
                socket.send_json({'type': 'topic', 'text': 'Ask about food.'})
                self.assertEqual(socket.receive_json()['type'], 'reply_segment')

    def test_http_translation_supports_both_targets_and_legacy_clients(self):
        with TestClient(create_app(StubProvider())) as client:
            for text, target, expected in [('你好', 'en', 'Nice to meet you!'),
                                           ('Hello', 'zh', '很高兴认识你！')]:
                response = client.post('/translate', json={'text': text, 'target': target})
                self.assertEqual(response.json(), {'translation': expected, 'target': target})
            self.assertEqual(client.post('/translate', json={'text': 'Hello'}).json(),
                             {'translation': '很高兴认识你！'})
            self.assertEqual(client.post('/translate', json={'text': 'Hello', 'target': 'fr'}).status_code, 400)

    def test_voice_finishes_before_slow_metadata_then_reuses_translation(self):
        provider = StubProvider()
        # Give a broken implementation a bounded wait before failing.
        safety_timer = threading.Timer(3, provider.release_metadata.set)
        safety_timer.start()
        try:
            with TestClient(create_app(provider)) as client:
                with client.websocket_connect('/chat/voice') as socket:
                    self.assertEqual(socket.receive_json()['type'], 'ready')
                    socket.send_json({'type': 'text', 'text': 'Hello'})
                    events = [socket.receive_json() for _ in range(4)]
                    self.assertEqual([e['type'] for e in events],
                                     ['transcript', 'reply_segment', 'audio', 'done'])
                    self.assertFalse(provider.release_metadata.is_set())
                    provider.release_metadata.set()
                    metadata = socket.receive_json()
                    self.assertEqual(metadata['type'], 'reply_meta')
                    segment = events[1]
                    socket.send_json({'type': 'translate', 'id': segment['id'], 'text': segment['text']})
                    self.assertEqual(socket.receive_json(), {
                        'type': 'reply_translation', 'id': segment['id'], 'translation': '很高兴认识你！'})
                    self.assertEqual(provider.direct_requests, 0)
        finally:
            provider.release_metadata.set()
            safety_timer.cancel()


if __name__ == '__main__':
    unittest.main()
