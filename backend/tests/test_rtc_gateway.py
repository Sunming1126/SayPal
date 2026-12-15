import asyncio
import os
import unittest
from unittest.mock import patch

from saypal.rtc_gateway import RtcCapacityError, RtcGateway, RtcSession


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


class GuestRtcGatewayTest(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        env = dict.fromkeys((
            'VOLC_RTC_APP_ID', 'VOLC_RTC_APP_KEY', 'VOLC_ACCESS_KEY',
            'VOLC_SECRET_KEY', 'OPENSPEECH_APP_ID', 'OPENSPEECH_ACCESS_TOKEN',
            'ARK_MODEL_ID',
        ), 'test')
        self.enterContext(patch.dict(os.environ, env, clear=True))
        self.now = self.enterContext(patch('saypal.rtc_gateway.time.time', return_value=1_800_000_000))
        self.gateway = RtcGateway()
        self.provider = self.enterContext(patch.object(self.gateway, '_call', return_value={}))

    def room(self, owner='alice'):
        return self.gateway.bootstrap(None, owner=owner)['sessionId']

    def calls(self):
        return [(action, body['RoomId'], body['TaskId'])
                for (action, body), _ in self.provider.await_args_list]

    async def test_only_the_owner_can_start_or_stop_a_room(self):
        for owner, other in [('alice', 'bob'), ('alice', None), (None, 'alice')]:
            with self.subTest(owner=owner, other=other):
                session = self.room(owner)
                self.provider.reset_mock()
                with self.assertRaises(KeyError):
                    await self.gateway.start(session, owner=other)
                self.provider.assert_not_awaited()
                started = await self.gateway.start(session, owner=owner)
                await self.gateway.stop(session, owner=other)
                self.assertEqual(await self.gateway.start(session, owner=owner), started)
                self.provider.assert_awaited_once()
                await self.gateway.stop(session, owner=owner)
                with self.assertRaises(KeyError):
                    await self.gateway.start(session, owner=owner)
                self.assertEqual([call[0] for call in self.calls()], ['StartVoiceChat', 'StopVoiceChat'])

    async def test_pending_start_reserves_a_slot_until_stop(self):
        first, second, third = self.room(), self.room(), self.room()
        await self.gateway.start(first, owner='alice')
        pending, release = asyncio.Event(), asyncio.Event()

        async def hold_start(action, body):
            pending.set()
            await release.wait()

        self.provider.side_effect = hold_start
        start = asyncio.create_task(self.gateway.start(second, owner='alice'))
        try:
            await asyncio.wait_for(pending.wait(), timeout=1)
            self.provider.side_effect = None
            with self.assertRaises(RtcCapacityError):
                await self.gateway.start(third, owner='alice')
            self.assertEqual(self.provider.await_count, 2)
            await self.gateway.start(self.room('bob'), owner='bob')
        finally:
            release.set()
            await start
        await self.gateway.stop(first, owner='alice')
        await self.gateway.start(third, owner='alice')

    async def test_global_limit_counts_only_started_or_pending_guest_tasks(self):
        for _ in range(17):
            self.room('idle')
        await self.gateway.start(self.room(None))
        for i in range(16):
            owner = f'guest-{i}'
            session = self.room(owner)
            await self.gateway.start(session, owner=owner)
        extra = self.room()
        with self.assertRaises(RtcCapacityError):
            await self.gateway.start(extra, owner='alice')
        self.assertEqual(self.provider.await_count, 17)
        await self.gateway.stop(session, owner=owner)
        await self.gateway.start(extra, owner='alice')

    async def test_uncertain_start_reuses_task_id_and_is_reaped_even_without_ack(self):
        session = self.room()
        self.provider.side_effect = TimeoutError
        for _ in range(2):
            with self.assertRaises(TimeoutError):
                await self.gateway.start(session, owner='alice')
        first, retry = self.calls()
        self.assertEqual(first, retry)
        self.provider.side_effect = None
        await self.gateway.start(self.room(), owner='alice')
        with self.assertRaises(RtcCapacityError):
            await self.gateway.start(self.room(), owner='alice')
        self.now.return_value += 1800
        self.room()  # A new bootstrap must not prune an unconfirmed cloud task.
        await self.gateway._stop_expired_guests()
        self.assertIn(('StopVoiceChat', *first[1:]), self.calls())

    async def test_failed_stop_blocks_restart_and_holds_capacity_until_cleanup_retries(self):
        first, second, third = self.room(), self.room(), self.room()
        await self.gateway.start(first, owner='alice')
        await self.gateway.start(second, owner='alice')
        stop = ('StopVoiceChat', *self.calls()[0][1:])
        self.provider.reset_mock()
        self.provider.side_effect = TimeoutError
        with self.assertRaises(TimeoutError):
            await self.gateway.stop(first, owner='alice')
        with self.assertRaises(KeyError):
            await self.gateway.start(first, owner='alice')
        with self.assertRaises(RtcCapacityError):
            await self.gateway.start(third, owner='alice')
        self.provider.side_effect = None
        self.now.return_value += 30
        await self.gateway._stop_expired_guests()
        await self.gateway._stop_expired_guests()
        self.assertEqual(self.calls(), [stop, stop])
        await self.gateway.start(third, owner='alice')

    async def test_expiry_and_shutdown_stop_only_due_guest_tasks_once(self):
        legacy = self.room(None)
        await self.gateway.start(legacy)
        guest = self.gateway.bootstrap(None, owner='alice')
        task = await self.gateway.start(guest['sessionId'], owner='alice')
        idle = self.room()
        self.now.return_value = guest['expiresAt'] - 1
        live = self.gateway.bootstrap(None, owner='bob')
        live_task = await self.gateway.start(live['sessionId'], owner='bob')
        self.provider.reset_mock()
        await self.gateway._stop_expired_guests()
        self.provider.assert_not_awaited()
        self.now.return_value = guest['expiresAt']
        for session in (idle, guest['sessionId']):
            with self.assertRaises(KeyError):
                await self.gateway.start(session, owner='alice')
        await self.gateway._stop_expired_guests()
        self.assertEqual(self.calls(), [('StopVoiceChat', guest['roomId'], task['taskId'])])
        await self.gateway.close()
        await self.gateway.close()
        self.assertEqual(self.calls(), [
            ('StopVoiceChat', guest['roomId'], task['taskId']),
            ('StopVoiceChat', live['roomId'], live_task['taskId']),
        ])
