import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/guest_voice_session.dart';
import 'package:saypal/core/config/app_config.dart';
import 'package:saypal/features/realtime/voice/voice_transport.dart';

final _nonce = 'c' * 43;

class _Identity implements VoiceInstallation {
  int signatures = 0;

  @override
  Future<String> publicKey() async => 'test-public-key';

  @override
  Future<String> sign(String challenge) async {
    expect(challenge, _nonce);
    signatures++;
    return 'test-signature';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Android bridge signs only the supplied challenge', () async {
    const channel = MethodChannel('saypal/guest_voice_identity');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'publicKey') {
        expect(call.arguments, isNull);
        return 'test-public-key';
      }
      expect(call.method, 'sign');
      expect(call.arguments, {'challenge': _nonce});
      return 'test-signature';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const identity = AndroidVoiceInstallation();
    expect(await identity.publicKey(), 'test-public-key');
    expect(await identity.sign(_nonce), 'test-signature');
  });

  test(
    'parallel warm-up, expiry and late rejections share one proof',
    () async {
      var now = DateTime.utc(2026, 12, 15);
      final identity = _Identity();
      var challenges = 0;
      final session = GuestVoiceSession(
        AppConfig.onlineVoiceUrl,
        identity: identity,
        now: () => now,
        client: MockClient((request) async {
          expect(request.headers['authorization'], isNull);
          expect(request.method, 'POST');
          expect(request.followRedirects, isFalse);
          expect(request.url.origin, 'https://onesay.top');
          final body = jsonDecode(request.body);
          if (request.url.path == '/saypal/voice/auth/guest/challenge') {
            expect(body, {'publicKey': 'test-public-key'});
            challenges++;
            return http.Response(jsonEncode({'challenge': _nonce}), 200);
          }
          expect(request.url.path, '/saypal/voice/auth/guest/session');
          expect(body, {
            'publicKey': 'test-public-key',
            'challenge': _nonce,
            'signature': 'test-signature',
          });
          return http.Response(
            jsonEncode({
              'accessToken': 'v' * 42 + '$challenges',
              'expiresIn': 1800,
            }),
            200,
          );
        }),
      );
      addTearDown(session.close);
      final warm = session.warmUp();
      final tokens = await Future.wait(
        List.generate(10, (_) => session.accessToken()),
      );
      await warm;
      expect(tokens.toSet(), hasLength(1));
      expect(identity.signatures, 1);
      now = now.add(const Duration(minutes: 28));
      expect(await session.accessToken(), tokens.first);
      now = now.add(const Duration(minutes: 1));
      final refreshed = await session.accessToken();
      expect(refreshed, isNot(tokens.first));
      expect(await session.accessToken(rejectedToken: tokens.first), refreshed);
      final rerun = await Future.wait(
        List.generate(5, (_) => session.accessToken(rejectedToken: refreshed)),
      );
      expect(rerun.toSet(), hasLength(1));
      expect(rerun.first, isNot(refreshed));
      expect(challenges, 3);
      expect(identity.signatures, 3);
    },
  );

  test(
    'offline launch recovers and rejects malformed or redirected exchanges',
    () async {
      final identity = _Identity();
      var calls = 0;
      final session = GuestVoiceSession(
        AppConfig.onlineVoiceUrl,
        identity: identity,
        client: MockClient((request) async {
          calls++;
          return switch (calls) {
            1 => throw http.ClientException('offline'),
            2 => http.Response(
              '{}',
              307,
              headers: {'location': 'https://example.test/'},
            ),
            3 => http.Response('{"challenge":"sign arbitrary content"}', 200),
            4 => http.Response('{}', 429),
            5 => http.Response(jsonEncode({'challenge': _nonce}), 200),
            _ => http.Response(
              jsonEncode({'accessToken': 't' * 43, 'expiresIn': 1800}),
              200,
            ),
          };
        }),
      );
      addTearDown(session.close);
      await session.warmUp();
      for (var i = 0; i < 2; i++) {
        await expectLater(session.accessToken(), throwsA(isA<VoiceFailure>()));
      }
      await expectLater(
        session.accessToken(),
        throwsA(
          isA<VoiceFailure>().having((e) => e.retryable, 'retryable', false),
        ),
      );
      expect(identity.signatures, 0);
      expect(await session.accessToken(), 't' * 43);
      expect(calls, 6);
    },
  );

  test(
    'an insecure service cannot receive the installation public key',
    () async {
      final session = GuestVoiceSession(
        'http://example.test',
        identity: _Identity(),
        client: MockClient((_) async => fail('network must not run')),
      );
      addTearDown(session.close);
      await expectLater(session.accessToken(), throwsA(isA<VoiceFailure>()));
    },
  );
}
