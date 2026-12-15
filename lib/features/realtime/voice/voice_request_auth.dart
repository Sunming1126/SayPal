import 'dart:io';

import '../../../core/config/app_config.dart';
import '../../../core/config/service_endpoint.dart';
import '../../../core/config/voice_session.dart';
import 'voice_transport.dart';

/// Check the destination before asking for a credential. A session belongs
/// only to the configured HTTPS service, including its path prefix.
Uri voiceServiceEndpoint(
  String baseUrl,
  String endpoint,
  VoiceSession? session,
) {
  final uri = resolveServiceEndpoint(baseUrl, endpoint);
  final path = Uri.tryParse(endpoint);
  final localDevelopment =
      session == null &&
      uri?.scheme == 'http' &&
      const ['localhost', '127.0.0.1', '::1'].contains(uri?.host);
  if (uri == null ||
      path == null ||
      path.hasScheme ||
      path.hasAuthority ||
      path.hasQuery ||
      path.hasFragment ||
      endpoint.split('/').any((segment) => segment == '..' || segment == '.') ||
      (uri.scheme != 'https' && !localDevelopment)) {
    throw const VoiceFailure('请配置有效的语音服务地址。', retryable: false);
  }
  if (session != null &&
      uri != resolveServiceEndpoint(AppConfig.instance.apiBaseUrl, endpoint)) {
    throw const VoiceFailure('请配置有效的语音服务地址。', retryable: false);
  }
  return uri;
}

class _AccessRejected implements Exception {
  const _AccessRejected();
}

void checkVoiceAccess(int status) {
  if (status == HttpStatus.unauthorized || status == HttpStatus.forbidden) {
    throw const _AccessRejected();
  }
  if (status == HttpStatus.tooManyRequests) {
    // A transport-level reconnect would just consume more of the quota.
    throw const VoiceFailure('当前请求较多，请稍后重试。', retryable: false);
  }
}

/// Retry only an explicit authentication rejection. A timeout, a redirect or
/// an upstream error may follow a successful operation and must not replay it.
Future<T> withVoiceAccess<T>({
  required VoiceSession? session,
  required String token,
  required bool Function() isClosed,
  required Future<T> Function(String token) send,
}) async {
  String? rejected;
  while (!isClosed()) {
    final current = session == null
        ? token
        : await session.accessToken(rejectedToken: rejected);
    if (isClosed()) break;
    if (session != null && (current.trim().isEmpty || current == rejected)) {
      throw const VoiceFailure('语音访问凭证无效或已过期。', retryable: false);
    }
    try {
      return await send(current);
    } on _AccessRejected {
      if (session == null || rejected != null) {
        throw VoiceFailure(
          current.isEmpty ? '语音服务需要访问凭证。' : '语音服务的访问凭证无效或已过期。',
          retryable: false,
        );
      }
      rejected = current;
    }
  }
  throw const VoiceFailure('语音连接已关闭。', retryable: false);
}
