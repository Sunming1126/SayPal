import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _channel = MethodChannel('saypal/debug_voice');
const _storageKey = 'saypal.debug.chat_token';

Future<String> loadVoiceCredential(
  FlutterSecureStorage storage,
  String compiledToken,
) async {
  if (!kDebugMode) return compiledToken;

  final launchToken = Platform.environment['SAYPAL_CHAT_TOKEN']?.trim();
  if (launchToken != null && launchToken.isNotEmpty) return launchToken;

  if (Platform.isAndroid) {
    try {
      final provisioned = (await _channel.invokeMethod<String>('read'))?.trim();
      if (provisioned != null && provisioned.isNotEmpty) {
        await storage.write(key: _storageKey, value: provisioned);
        await _channel.invokeMethod<void>('clear');
        return provisioned;
      }
    } on MissingPluginException {
      // Existing debug hosts may not expose the native provisioning channel.
    } on PlatformException {
      // Use the existing credential if the one-time transfer cannot be read.
    }
  }

  if (compiledToken.isNotEmpty) {
    await storage.write(key: _storageKey, value: compiledToken);
    return compiledToken;
  }
  return await storage.read(key: _storageKey) ?? '';
}
