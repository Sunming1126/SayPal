import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saypal/app/voice_chat_providers.dart';
import 'package:saypal/core/config/app_config.dart';
import 'package:saypal/core/config/voice_session.dart';
import 'package:saypal/features/realtime/voice/conversation_context.dart';
import 'package:saypal/features/realtime/voice/rtc_voice_transport.dart';
import 'package:saypal/features/realtime/voice/voice_transport.dart';
import 'package:saypal/features/realtime/voice/websocket_voice_transport.dart';
import 'package:saypal/features/scenario/models/practice_catalog.dart';
import 'package:saypal/features/scenario/providers/practice_providers.dart';

class _Session implements VoiceSession {
  final calls = <String?>[];
  String current = 'first';
  bool refresh = true;
  Completer<String>? pending;

  @override
  Future<String> accessToken({String? rejectedToken}) async {
    calls.add(rejectedToken);
    if (pending != null) return pending!.future;
    if (refresh && rejectedToken == current) current = 'second';
    return current;
  }
}

void main() {
  final base = AppConfig.instance.apiBaseUrl;
  late _Session session;
  setUp(() => session = _Session());

  RtcVoiceSessionApi open(MockClientHandler handler, {String? url}) {
    final api = RtcVoiceSessionApi(
      url ?? base,
      session: session,
      token: 'legacy',
      client: MockClient(handler),
    );
    addTearDown(api.close);
    return api;
  }

  test(
    'each business request gets the latest credential from the provider',
    () async {
      final container = ProviderContainer(
        overrides: [voiceSessionProvider.overrideWithValue(session)],
      );
      addTearDown(container.dispose);
      expect(container.read(rtcVoiceSessionApiProvider).session, same(session));
      final headers = <String?>[];
      final api = open((request) async {
        expect(request.followRedirects, isFalse);
        headers.add(request.headers[HttpHeaders.authorizationHeader]);
        return http.Response('{}', 200);
      });
      await api.post('ielts/speaking/examiner', {'answer': 'I study.'});
      session.current = 'rotated';
      await api.post('practice/hint', {});
      expect(headers, ['Bearer first', 'Bearer rotated']);
      expect(session.calls, [null, null]);
    },
  );

  for (final status in [401, 403]) {
    test(
      'HTTP $status refreshes the specific rejected credential exactly once',
      () async {
        final requests = <http.Request>[];
        final api = open((request) async {
          requests.add(request);
          return http.Response('{}', requests.length == 1 ? status : 200);
        });
        await api.post('rtc/session/current/start', {'text': '中文'});
        expect(session.calls, [null, 'first']);
        expect(requests.map((request) => request.headers['authorization']), [
          'Bearer first',
          'Bearer second',
        ]);
        expect(requests.first.bodyBytes, requests.last.bodyBytes);
        expect(jsonDecode(utf8.decode(requests.last.bodyBytes)), {
          'text': '中文',
        });
        expect(requests.first.url, requests.last.url);
      },
    );
  }

  test(
    'a second denial and an unchanged token stop without more replays',
    () async {
      var sent = 0;
      final api = open((request) async {
        sent++;
        return http.Response('{}', 403);
      });
      final denied = throwsA(
        isA<VoiceFailure>().having((e) => e.retryable, 'retryable', isFalse),
      );
      await expectLater(api.post('speak', {}), denied);
      expect(sent, 2);
      session.refresh = false;
      await expectLater(api.post('speak', {}), denied);
      expect(sent, 3);
      expect(session.calls, [null, 'first', null, 'second']);
    },
  );

  test(
    'an empty session credential never falls back to the static token',
    () async {
      session.current = '';
      final api = open(
        (_) async => fail('must not send an unauthenticated request'),
      );
      await expectLater(api.post('speak', {}), throwsA(isA<VoiceFailure>()));
      expect(session.calls, [null]);
    },
  );

  for (final status in [303, 307, 429, 503]) {
    test(
      'HTTP $status does not refresh or replay a business request',
      () async {
        var sent = 0;
        final api = open((request) async {
          sent++;
          expect(request.followRedirects, isFalse);
          return http.Response(
            '{}',
            status,
            headers: {'location': 'https://elsewhere.test/'},
          );
        });
        await expectLater(
          api.post('rtc/session/bootstrap', {}),
          throwsA(
            status == 429
                ? isA<VoiceFailure>()
                      .having((e) => e.message, 'message', contains('稍后重试'))
                      .having((e) => e.retryable, 'retryable', isFalse)
                : isA<VoiceFailure>(),
          ),
        );
        expect(sent, 1);
        expect(session.calls, [null]);
      },
    );
  }

  test(
    'joining during a rate-limited prefetch does not bootstrap again',
    () async {
      var sent = 0;
      final api = open((request) async {
        sent++;
        return http.Response('{}', 429);
      });
      api.prefetchFreeChat();
      await expectLater(
        api.take(const ConversationContext.freeChat()),
        throwsA(
          isA<VoiceFailure>().having((e) => e.retryable, 'retryable', isFalse),
        ),
      );
      expect(sent, 1);
      expect(session.calls, [null]);
    },
  );

  test('a timeout does not replay a possibly successful request', () async {
    final pending = Completer<http.Response>();
    var sent = 0;
    final api = open((request) {
      sent++;
      return pending.future;
    });
    await expectLater(
      api.post('scene-draft', {}, timeout: const Duration(milliseconds: 10)),
      throwsA(isA<TimeoutException>()),
    );
    pending.complete(http.Response('{}', 401));
    await Future<void>.delayed(Duration.zero);
    expect(sent, 1);
    expect(session.calls, [null]);
  });

  test('closing the client during authorization prevents sending', () async {
    session.pending = Completer<String>();
    final api = open((_) async => fail('client was closed'));
    final result = api.post('translate', {});
    api.close();
    session.pending!.complete('unused');
    await expectLater(result, throwsA(isA<VoiceFailure>()));
  });

  test(
    'untrusted destinations are blocked before resolving credentials',
    () async {
      for (final (url, endpoint) in [
        ('https://elsewhere.test', 'speak'),
        ('http://127.0.0.1:8080', 'speak'),
        ('http://example.test', 'speak'),
        ('$base/other', 'speak'),
        (base, 'https://elsewhere.test/speak'),
        (base, '//elsewhere.test/speak'),
        (base, '../speak'),
      ]) {
        final api = open((_) async => fail('untrusted URL'), url: url);
        await expectLater(api.post(endpoint, {}), throwsA(isA<VoiceFailure>()));
      }
      final voice = WebsocketVoiceTransport(
        'http://127.0.0.1:8080',
        session: session,
      );
      addTearDown(voice.close);
      await expectLater(
        voice.connect(context: const ConversationContext.freeChat()),
        throwsA(isA<VoiceFailure>()),
      );
      expect(session.calls, isEmpty);
    },
  );

  test(
    'a legacy loopback client keeps its token and never retries a denial',
    () async {
      var sent = 0;
      final api = RtcVoiceSessionApi(
        'http://127.0.0.1:8080',
        token: 'legacy',
        client: MockClient((request) async {
          sent++;
          expect(request.headers['authorization'], 'Bearer legacy');
          return http.Response('{}', 401);
        }),
      );
      addTearDown(api.close);
      await expectLater(api.post('speak', {}), throwsA(isA<VoiceFailure>()));
      expect(sent, 1);
    },
  );

  test(
    'custom drafts use the shared session and retain the offline fallback',
    () async {
      var sent = 0;
      final api = open((request) async {
        expect(request.url.path, endsWith('/scene-draft'));
        final body = jsonDecode(utf8.decode(request.bodyBytes));
        expect(body['learnerRole'], 'student');
        expect(body['idea'], contains('ask for a book'));
        sent++;
        if (sent == 1) return http.Response('{}', 403);
        if (sent == 3) return http.Response('{}', 503);
        expect(request.headers['authorization'], 'Bearer second');
        return http.Response(
          jsonEncode({
            'id': 'generated',
            'title': 'Library',
            'learnerRole': 'student',
            'aiRole': 'librarian',
            'situation': 'ask for a book',
            'objectives': ['greet', 'ask', 'thank'],
            'createdAt': 0,
          }),
          200,
        );
      });
      final container = ProviderContainer(
        overrides: [rtcVoiceSessionApiProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final drafts = container.read(sceneDraftRepositoryProvider);
      const seed = SceneDraftSeed(
        learnerRole: ' student ',
        aiRole: 'librarian',
        situation: 'ask for a book',
      );
      expect((await drafts.generate(seed)).id, 'generated');
      expect((await drafts.generate(seed)).id, startsWith('local-draft-'));
      expect(session.calls, [null, 'first', null]);
    },
  );

  test(
    'WebSocket upgrades use the session and refresh only once on rejection',
    () async {
      final voice = WebsocketVoiceTransport(base, session: session);
      addTearDown(voice.close);
      await HttpOverrides.runZoned(
        () => expectLater(
          voice.connect(context: const ConversationContext.freeChat()),
          throwsA(
            isA<VoiceFailure>().having(
              (e) => e.retryable,
              'retryable',
              isFalse,
            ),
          ),
        ),
        createHttpClient: (_) => _DeniedUpgrade(),
      );
      expect(session.calls, [null, 'first']);
    },
  );

  test(
    'WebSocket upgrade will not forward a bearer through a redirect',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final paths = <String>[];
      server.listen((request) async {
        paths.add(request.uri.path);
        request.response.statusCode = HttpStatus.temporaryRedirect;
        request.response.headers.set(HttpHeaders.locationHeader, '/other');
        await request.response.close();
      });
      final voice = WebsocketVoiceTransport(
        'http://127.0.0.1:${server.port}',
        token: 'legacy',
      );
      addTearDown(voice.close);
      await expectLater(
        voice.connect(context: const ConversationContext.freeChat()),
        throwsA(isA<VoiceFailure>()),
      );
      expect(paths, ['/chat/voice']);
    },
  );
}

class _DeniedUpgrade implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    expect(url.scheme, 'https');
    throw const WebSocketException('Rejected', 403);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
