import base64
import gzip
import json
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

from saypal.app import create_app


class StubProvider:
    def __init__(self):
        self.segment_sizes = []

    async def recognize(self, queue, _partial, *, text_limit, require_final):
        assert text_limit == 4000
        assert require_final
        audio = bytearray()
        while (chunk := await queue.get()) is not None:
            audio.extend(chunk)
        self.segment_sizes.append(len(audio))
        assert len(audio) <= 20 * 16000 * 2
        assert all(byte == 0 for byte in audio)
        return f'  Segment {len(self.segment_sizes)}. '

    async def reply(self, history, *, system_prompt, max_tokens):
        assert 'Do not rate pronunciation' in system_prompt
        assert max_tokens == 750
        assert json.loads(history[0]['content'])[0]['part'] == 2
        self.report_answers = json.loads(history[0]['content'])
        self.report_prompt = system_prompt
        return {'reply': '可以补充参观的细节。'}


class IeltsSpeakingTest(unittest.TestCase):
    def test_part_two_feedback_keeps_bounded_cue_and_input_type(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(provider)) as client:
                url = '/ielts/speaking/feedback'
                answer = {'part': 2, 'question': 'Describe a museum.', 'answer': 'I went last year.',
                          'input': 'text', 'cue': 'Where it is\nWhat you saw'}
                assert client.post(url, json={'answers': [answer]}).status_code == 200
                assert provider.report_answers == [answer]
                assert 'omitted point' in provider.report_prompt
                for invalid in ['a' * 1201, ['raw'], None]:
                    bad = {**answer, 'cue': invalid}
                    assert client.post(url, json={'answers': [bad]}).status_code == 400

    def test_transcription_reuses_native_auth_and_accepts_full_part_two(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN='test-token'):
            with TestClient(create_app(provider)) as client:
                url = '/ielts/speaking/transcribe'
                assert client.post(url, json={}).status_code == 403
                headers = {'Authorization': 'Bearer test-token'}
                assert client.post(url, json={'pcm': '!!'}, headers=headers).status_code == 400
                pcm = base64.b64encode(gzip.compress(b'\0' * (120 * 16000 * 2))).decode()
                response = client.post(url, json={'pcmGzip': pcm}, headers=headers)
                assert response.json() == {
                    'text': ' '.join(f'Segment {n}.' for n in range(1, 8))
                }
                assert sum(provider.segment_sizes) == 120 * 16000 * 2
                payload = base64.b64encode(gzip.compress(b'\0' * (120 * 16000 * 2 + 2))).decode()
                assert client.post(url, json={'pcmGzip': payload}, headers=headers).status_code == 400


    def test_feedback_accepts_only_valid_answer_data(self):
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(StubProvider())) as client:
                url = '/ielts/speaking/feedback'
                assert client.post(url, json={'answers': []}).status_code == 400
                answers = [{'part': 2, 'question': 'Describe a museum.', 'answer': 'I visited a museum.'}]
                assert client.post(url, json={'answers': answers}).json() == {
                    'feedback': '可以补充参观的细节。'
                }
