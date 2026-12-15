import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/config/service_endpoint.dart';
import '../core/config/voice_session.dart';
import '../features/realtime/voice/voice_transport.dart';

/// The private key is generated per installation and never crosses this bridge.
abstract interface class VoiceInstallation {
  Future<String> publicKey();
  Future<String> sign(String challenge);
}

class AndroidVoiceInstallation implements VoiceInstallation {
  const AndroidVoiceInstallation();

  static const _channel = MethodChannel('saypal/guest_voice_identity');

  @override
  Future<String> publicKey() async =>
      await _channel.invokeMethod<String>('publicKey') ?? '';

  @override
  Future<String> sign(String challenge) async =>
      await _channel.invokeMethod<String>('sign', {'challenge': challenge}) ??
      '';
}

/// Proof of installation key ownership, independent of login and membership.
/// Only the Android Keystore key survives a process restart.
class GuestVoiceSession implements VoiceSession {
  GuestVoiceSession(
    this.baseUrl, {
    this._identity = const AndroidVoiceInstallation(),
    http.Client? client,
    DateTime Function()? now,
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  final String baseUrl;
  final VoiceInstallation _identity;
  final http.Client _client;
  final DateTime Function() _now;
  Future<String>? _refresh;
  String? _token;
  DateTime? _refreshAt;
  static final _challenge = RegExp(r'^[a-zA-Z0-9_-]{43}$');
  static final _bearer = RegExp(r'^[a-zA-Z0-9._~-]{32,256}$');

  Future<void> warmUp() async {
    try {
      await accessToken();
    } on VoiceFailure {
      // An offline launch must not block the app or suppress the next attempt.
    }
  }

  @override
  Future<String> accessToken({String? rejectedToken}) {
    final current = _token;
    if (current != null &&
        current != rejectedToken &&
        _now().isBefore(_refreshAt!)) {
      return Future.value(current);
    }
    _token = null;
    // RTC prefetch, hints, and the first question can start concurrently.
    return _refresh ??= _issue().whenComplete(() => _refresh = null);
  }

  Future<String> _issue() async {
    try {
      final started = _now();
      final publicKey = await _identity.publicKey().timeout(
        const Duration(seconds: 8),
      );
      if (publicKey.isEmpty) throw const FormatException();
      final proof = await _post('challenge', {'publicKey': publicKey});
      final challenge = proof['challenge'];
      if (challenge is! String || !_challenge.hasMatch(challenge)) {
        throw const FormatException();
      }
      final signature = await _identity
          .sign(challenge)
          .timeout(const Duration(seconds: 5));
      if (signature.isEmpty) throw const FormatException();
      final response = await _post('session', {
        'publicKey': publicKey,
        'challenge': challenge,
        'signature': signature,
      });
      final token = response['accessToken'];
      final ttl = response['expiresIn'];
      if (token is! String ||
          !_bearer.hasMatch(token) ||
          ttl is! int ||
          ttl < 1 ||
          ttl > 86400) {
        throw const FormatException();
      }
      // Renew slightly early and use the request start time to cover latency.
      final margin = (ttl ~/ 5).clamp(0, 60);
      _refreshAt = started.add(Duration(seconds: ttl - margin));
      _token = token;
      return token;
    } on VoiceFailure {
      rethrow;
    } on PlatformException {
      throw const VoiceFailure('无法使用设备安全存储，请解锁手机后重试。');
    } on Exception {
      throw const VoiceFailure('语音服务连接失败，请检查网络后重试。');
    }
  }

  Future<Map<String, dynamic>> _post(
    String step,
    Map<String, String> body,
  ) async {
    final uri = resolveServiceEndpoint(baseUrl, 'auth/guest/$step');
    if (uri == null || uri.scheme != 'https') {
      throw const VoiceFailure('语音服务地址配置错误。', retryable: false);
    }
    final request = http.Request('POST', uri)
      ..followRedirects = false
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(body);
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 429) {
      throw const VoiceFailure('语音服务请求较多，请稍后重试。', retryable: false);
    }
    if (response.statusCode == 403) {
      throw const VoiceFailure('此设备暂时无法使用语音服务，请联系管理员。', retryable: false);
    }
    if (response.statusCode != 200) {
      throw const VoiceFailure('暂时无法完成语音服务授权，请稍后重试。');
    }
    final value = jsonDecode(utf8.decode(response.bodyBytes));
    if (value is! Map<String, dynamic>) throw const FormatException();
    return value;
  }

  void close() => _client.close();
}
