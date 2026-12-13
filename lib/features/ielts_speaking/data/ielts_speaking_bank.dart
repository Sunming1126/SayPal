import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ielts_speaking_mock.dart';

const ieltsSpeakingBankAsset = 'assets/content/ielts_speaking_mock_sets.json';
const ieltsSpeakingSourceName = 'BandReady · CC0 1.0';

final ieltsSpeakingBankProvider = FutureProvider<List<IeltsSpeakingMock>>(
  (ref) async => decodeIeltsSpeakingBank(
    await rootBundle.loadString(ieltsSpeakingBankAsset),
  ),
);

List<IeltsSpeakingMock> decodeIeltsSpeakingBank(String text) =>
    (jsonDecode(text) as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(IeltsSpeakingMock.fromJson)
        .toList(growable: false);
