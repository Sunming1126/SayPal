import os
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient

from saypal.app import create_app
from saypal.practice_catalog import conversation_prompt, validate_context
from saypal.rtc_gateway import RtcGateway


class PromptRecorder:
    def __init__(self):
        self.prompt = ''

    def missing(self):
        return []

    async def stream_reply(self, history, system_prompt=''):
        self.prompt = system_prompt
        yield 'Let us practice!'

    async def speak(self, text):
        return 'YXVkaW8='


class LearningModeTest(unittest.TestCase):
    def test_variant_owns_its_prompt_even_if_the_profile_uses_another_level(self):
        openers = {
            'beginner': 'Milk or juice?',
            'intermediate': 'What drink and size',
            'advanced': 'What matters most in a replacement?',
        }
        for level, opener in openers.items():
            packet = {
                'kind': 'customRoleplay', 'catalogId': 'cafe-order',
                'learningMode': 'advanced' if level == 'beginner' else 'beginner',
                'roleplayLevel': level, 'objectives': ['ignored client goals'],
            }
            context = validate_context(packet)
            self.assertEqual(context['learningMode'], level)
            self.assertEqual(len(context['item']['objectives']), 3)
            prompt = conversation_prompt(context, '')
            self.assertIn(opener, prompt)
            self.assertNotIn('ignored client goals', prompt)
        with self.assertRaisesRegex(ValueError, 'unknown_roleplay_level'):
            validate_context({'kind': 'roleplay', 'catalogId': 'neighbor-chat', 'roleplayLevel': 'advanced'})
        legacy = validate_context({'kind': 'roleplay', 'catalogId': 'cafe-order'})
        self.assertEqual(legacy['item']['objectives'][0], '说明想要的饮品')

    def test_scene_goals_and_learner_mode_are_independent(self):
        context = validate_context({
            'kind': 'roleplay',
            'catalogId': 'university-seminar',
            'learningMode': 'beginner',
        })
        prompt = conversation_prompt(context, 'Legacy prompt. ')
        self.assertIn('primary school beginner', prompt)
        self.assertIn('大学研讨课讨论', prompt)
        self.assertIn('反例', prompt)
        self.assertNotIn('Legacy prompt', prompt)

    def test_missing_or_unknown_mode_preserves_legacy_free_chat(self):
        for extra in ({}, {'learningMode': 'future-level'}, {'learningMode': []}):
            self.assertIsNone(validate_context({'kind': 'freeChat', **extra}))
        self.assertEqual(conversation_prompt(None, 'Legacy prompt.'), 'Legacy prompt.')

    def test_websocket_selects_the_teaching_style_without_scene_progress(self):
        provider = PromptRecorder()
        expected = {
            'beginner': 'primary school beginner',
            'intermediate': 'secondary-school English',
            'advanced': 'trade-off or a counterexample',
        }
        with TestClient(create_app(provider)) as client:
            for mode, cue in expected.items():
                with self.subTest(mode=mode), client.websocket_connect('/chat/voice') as ws:
                    self.assertEqual(ws.receive_json()['type'], 'ready')
                    ws.send_json({'type': 'configure', 'context': {
                        'kind': 'freeChat', 'learningMode': mode,
                    }})
                    self.assertEqual(ws.receive_json()['type'], 'configured')
                    ws.send_json({'type': 'text', 'text': 'What should we do this weekend?'})
                    events = [ws.receive_json()['type'] for _ in range(4)]
                    self.assertEqual(events, ['transcript', 'reply_segment', 'audio', 'done'])
                    self.assertIn(cue, provider.prompt)


class RtcLearningModeTest(unittest.IsolatedAsyncioTestCase):
    async def test_rtc_room_uses_the_same_teaching_policy(self):
        env = dict.fromkeys((
            'VOLC_RTC_APP_ID', 'VOLC_RTC_APP_KEY', 'VOLC_ACCESS_KEY',
            'VOLC_SECRET_KEY', 'ARK_MODEL_ID', 'ARK_API_KEY',
        ), 'test')
        env.update(VOLC_RTC_API_VERSION='2025-06-01', RTC_SPEECH_AUTH_MODE='public')
        gateway = RtcGateway()
        prompts = []

        async def record_request(action, body):
            if action == 'StartVoiceChat':
                prompts.extend(body['Config']['LLMConfig']['SystemMessages'])

        with patch.dict(os.environ, env, clear=True), patch.object(gateway, '_call', record_request):
            for mode in ('beginner', 'intermediate', 'advanced'):
                context = validate_context({'kind': 'freeChat', 'learningMode': mode})
                session = gateway.bootstrap(context)['sessionId']
                await gateway.start(session)
                await gateway.stop(session)
                self.assertEqual(prompts[-1], conversation_prompt(context, ''))
        self.assertEqual(len(set(prompts)), 3)
