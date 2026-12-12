import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

final voiceChatTokenProvider = Provider<String>((ref) => AppConfig.chatToken);
