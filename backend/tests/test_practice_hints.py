import json
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

from saypal.app import create_app


class StubProvider:
    async def reply(self, history, *, system_prompt, max_tokens):
        self.prompt = system_prompt
        self.context = json.loads(history[0]['content'])
        return {'reply': '先说一个细节。 For example, I went with a friend.'}


class PracticeHintsTest(unittest.TestCase):
    def test_discussion_follows_the_latest_claim_without_repeating_the_cue(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(provider)) as client:
                body = {'mode': 'ielts', 'part': 3, 'followUp': True,
                        'cue': 'Describe a useful skill that you learned outside school.',
                        'question': 'Would you say instant feedback makes practical skills more motivating to learn?',
                        'dialogue': 'Learner: You can taste your cooking right away.'}
                self.assertEqual(client.post('/practice/hint', json=body).status_code, 200)
                self.assertEqual(provider.context['cue'], '')
                self.assertEqual(provider.context['question'], body['question'])
                self.assertEqual(provider.context['dialogue'], body['dialogue'])
                self.assertIn('position first', provider.prompt)
                self.assertIn('general discussion', provider.prompt)

    def test_part_two_follow_up_uses_the_actual_question_instead_of_the_long_turn(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(provider)) as client:
                body = {'mode': 'ielts', 'part': 2, 'followUp': True,
                        'question': 'Would you cook it again?', 'cue': 'Describe a meal.\nWho was there?',
                        'dialogue': 'Learner: I made dumplings for the first time.'}
                self.assertEqual(client.post('/practice/hint', json=body).status_code, 200)
                self.assertIn('rounding-off question', provider.prompt)
                self.assertIn('one English sentence', provider.prompt)
                self.assertNotIn('brief speaking outline', provider.prompt)
                self.assertTrue(provider.context['followUp'])
                self.assertEqual(provider.context['question'], body['question'])
                self.assertEqual(provider.context['dialogue'], body['dialogue'])
                self.assertEqual(provider.context['cue'], '')
                for field in ({'followUp': 'true'}, {'followUp': 1}, {'cue': 'x' * 1201}):
                    self.assertEqual(client.post('/practice/hint', json={**body, **field}).status_code, 400)

    def test_followups_and_refresh_keep_context_bounded(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(provider)) as client:
                body = {'mode': 'ielts', 'part': 1, 'question': 'How long does that take?',
                        'dialogue': 'Learner: I study music.', 'previousHint': 'I usually spend ...'}
                self.assertEqual(client.post('/practice/hint', json=body).status_code, 200)
                self.assertEqual(provider.context['dialogue'], body['dialogue'])
                self.assertEqual(provider.context['previousHint'], body['previousHint'])
                for key, limit in [('dialogue', 2500), ('previousHint', 600)]:
                    invalid = dict(body, **{key: 'a' * (limit + 1)})
                    self.assertEqual(client.post('/practice/hint', json=invalid).status_code, 400)
                self.assertEqual(client.post('/practice/hint', json={'mode': 'chat'}).status_code, 200)
                self.assertIn('everyday reason', provider.prompt)
                self.assertNotIn('previousHint', provider.context)

    def test_uses_part_specific_guidance_and_cue_card(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN='test-token'):
            with TestClient(create_app(provider)) as client:
                url = '/practice/hint'
                self.assertEqual(client.post(url, json={}).status_code, 403)
                headers = {'Authorization': 'Bearer test-token'}
                for part, expected in [(1, 'direct reply'), (2, 'speaking outline'), (3, 'counterpoint')]:
                    payload = {'mode': 'ielts', 'part': part, 'question': 'Describe a festival.',
                               'cue': 'Who was there?'}
                    response = client.post(url, json=payload, headers=headers)
                    self.assertEqual(response.status_code, 200)
                    self.assertIn('For example', response.json()['hint'])
                    self.assertIn(expected, provider.prompt)
                    self.assertEqual(provider.context['cue'], 'Who was there?')
                self.assertEqual(client.post(url, json={'mode': 'ielts', 'part': True},
                                             headers=headers).status_code, 400)

    def test_free_chat_uses_learning_mode_and_context(self):
        provider = StubProvider()
        with patch.dict('os.environ', SAYPAL_CHAT_TOKEN=''):
            with TestClient(create_app(provider)) as client:
                url = '/practice/hint'
                response = client.post(url, json={'mode': 'chat', 'learningMode': 'beginner',
                                                 'dialogue': 'Assistant: What do you like?'})
                self.assertEqual(response.status_code, 200)
                self.assertIn('two familiar choices', provider.prompt)
                self.assertEqual(provider.context['dialogue'], 'Assistant: What do you like?')
