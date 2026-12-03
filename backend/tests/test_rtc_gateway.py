import asyncio
import os
import unittest
from unittest.mock import patch

from saypal.rtc_gateway import RtcGateway, RtcSession


class RtcGatewayTest(unittest.IsolatedAsyncioTestCase):
    async def test_new_api_uses_ark_key_and_public_speech_without_legacy_credentials(self):
        env = dict.fromkeys((
            'VOLC_RTC_APP_ID', 'VOLC_RTC_APP_KEY', 'VOLC_ACCESS_KEY',
            'VOLC_SECRET_KEY', 'ARK_MODEL_ID', 'ARK_API_KEY',
        ), 'test')
        env.update(VOLC_RTC_API_VERSION='2025-06-01', RTC_SPEECH_AUTH_MODE='public')
        gateway = RtcGateway()
        requests = []

        async def call(action, body):
            requests.append((action, body))

        with patch.dict(os.environ, env, clear=True), patch.object(gateway, '_call', call):
            self.assertEqual(gateway.missing(), [])
            session_id = gateway.bootstrap(None)['sessionId']
            await gateway.start(session_id)
            await gateway.stop(session_id)
        config = requests[0][1]['Config']
        self.assertEqual(config['LLMConfig']['ModelName'], 'test')
        self.assertEqual(config['LLMConfig']['APIKey'], 'test')
        self.assertNotIn('EndPointId', config['LLMConfig'])
        self.assertNotIn('AppId', config['ASRConfig']['ProviderParams'])
        self.assertNotIn('AccessToken', config['ASRConfig']['ProviderParams'])
        self.assertEqual(config['TTSConfig']['ProviderParams']['Credential'], {'ResourceId': 'seed-tts-2.0'})
        self.assertEqual(requests[-1][0], 'StopVoiceChat')

    def test_new_api_requires_ark_key(self):
        with patch.dict(os.environ, {'VOLC_RTC_API_VERSION': '2025-06-01',
                                     'RTC_SPEECH_AUTH_MODE': 'public'}, clear=True):
            self.assertIn('ARK_API_KEY', RtcGateway.missing())
            self.assertNotIn('OPENSPEECH_APP_ID', RtcGateway.missing())

    async def test_tutoring_answers_after_silence_and_uses_the_same_task_to_stop(self):
        env = {
            'VOLC_RTC_APP_ID': 'test-app',
            'VOLC_RTC_API_VERSION': '2025-06-01',
            'RTC_SPEECH_AUTH_MODE': 'public',
            'ARK_MODEL_ID': 'test-model',
            'ARK_API_KEY': 'test-ark-key',
        }
        gateway = RtcGateway()
        requests = []

        async def call(action, body):
            requests.append((action, body))

        session = RtcSession(
            'session', 'tutor_room', 'learner', 'teacher', None, 0,
            attempted_task_id='ChatTask01_123',
        )
        with patch.dict(os.environ, env, clear=True), patch.object(gateway, '_call', call):
            task = await gateway.start_tutoring(session, 'School lesson', 'Is your school big?')
            await gateway.stop_task(session.room_id, task)
        start = requests[0][1]
        self.assertEqual(start['AgentConfig']['WelcomeMessage'], 'Is your school big?')
        self.assertEqual(start['Config']['LLMConfig']['SystemMessages'], ['School lesson'])
        self.assertEqual(start['Config']['ASRConfig']['TurnDetectionMode'], 0)
        self.assertNotIn('ExpireTime', start['Config']['ASRConfig']['VADConfig'])
        self.assertEqual(requests[-1], ('StopVoiceChat', {
            'AppId': 'test-app', 'RoomId': 'tutor_room', 'TaskId': 'ChatTask01_123',
        }))

    async def test_stream_mode_matches_the_asr_resource(self):
        env = dict.fromkeys((
            'VOLC_RTC_APP_ID', 'VOLC_RTC_APP_KEY', 'VOLC_ACCESS_KEY',
            'VOLC_SECRET_KEY', 'OPENSPEECH_APP_ID', 'OPENSPEECH_ACCESS_TOKEN',
            'ARK_MODEL_ID',
        ), 'test')
        for override, expected, stream_mode in [
            ('', 'volc.seedasr.sauc.duration', 2),
            ('volc.bigasr.sauc.duration', 'volc.bigasr.sauc.duration', None),
        ]:
            gateway = RtcGateway()

            async def call(action, body):
                params = body['Config']['ASRConfig']['ProviderParams']
                self.assertEqual(params['ApiResourceId'], expected)
                self.assertEqual(params.get('StreamMode'), stream_mode)

            with patch.dict(os.environ, dict(env, RTC_ASR_RESOURCE_ID=override)), patch.object(gateway, '_call', call):
                session_id = gateway.bootstrap(None)['sessionId']
                await gateway.start(session_id)

    async def test_stop_during_start_stops_the_same_cloud_task(self):
        gateway = RtcGateway()
        starting = asyncio.Event()
        release_start = asyncio.Event()
        calls = []

        async def call(action, body):
            calls.append((action, body['TaskId']))
            if action == 'StartVoiceChat':
                starting.set()
                await release_start.wait()

        env = dict.fromkeys((
            'VOLC_RTC_APP_ID', 'VOLC_RTC_APP_KEY', 'VOLC_ACCESS_KEY',
            'VOLC_SECRET_KEY', 'OPENSPEECH_APP_ID', 'OPENSPEECH_ACCESS_TOKEN',
            'ARK_MODEL_ID',
        ), 'test')
        with patch.dict(os.environ, env), patch.object(gateway, '_call', call):
            session_id = gateway.bootstrap(None)['sessionId']
            self.assertEqual(calls, [])
            start = asyncio.create_task(gateway.start(session_id))
            await asyncio.wait_for(starting.wait(), timeout=1)
            stop = asyncio.create_task(gateway.stop(session_id))
            await asyncio.sleep(0)
            self.assertFalse(stop.done())
            release_start.set()
            started, _ = await asyncio.gather(start, stop)
            self.assertEqual(calls, [
                ('StartVoiceChat', started['taskId']),
                ('StopVoiceChat', started['taskId']),
            ])
            await gateway.stop(session_id)
            with self.assertRaises(KeyError):
                await gateway.start(session_id)
