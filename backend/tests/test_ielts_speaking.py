import base64
import json
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

from saypal.app import create_app


class StubProvider:
    async def recognize(self, queue, _partial, *, text_limit):
        assert text_limit == 4000
        audio = bytearray()
        while (chunk := await queue.get()) is not None:
            audio.extend(chunk)
        assert audio == b'\0' * (120 * 16000 * 2)
        return '  I visited a museum. '

    async def reply(self, history, *, system_prompt, max_tokens):
        assert 'Do not rate pronunciation' in system_prompt
        assert max_tokens == 750
        assert json.loads(history[0]['content'])[0]['part'] == 2
        return {'reply': '可以补充参观的细节。'}


class IeltsSpeakingTest(unittest.TestCase):
    def test_transcription_reuses_native_auth_and_accepts_full_part_two(self):
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN='test-token'):
            with TestClient(create_app(StubProvider())) as client:
                url = '/ielts/speaking/transcribe'
                assert client.post(url, json={}).status_code == 403
                headers = {'Authorization': 'Bearer test-token'}
                assert client.post(url, json={'pcm': '!!'}, headers=headers).status_code == 400
                pcm = base64.b64encode(b'\0' * (120 * 16000 * 2)).decode()
                response = client.post(url, json={'pcm': pcm}, headers=headers)
                assert response.json() == {'text': 'I visited a museum.'}


    def test_feedback_accepts_only_valid_answer_data(self):
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(StubProvider())) as client:
                url = '/ielts/speaking/feedback'
                assert client.post(url, json={'answers': []}).status_code == 400
                answers = [{'part': 2, 'question': 'Describe a museum.', 'answer': 'I visited a museum.'}]
                assert client.post(url, json={'answers': answers}).json() == {
                    'feedback': '可以补充参观的细节。'
                }
