import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../models/vocab_models.dart';

/// Each lookup decompresses at most two small buckets of the bundled lexicon.
class OfflineWordDictionary {
  OfflineWordDictionary({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const _asset = 'assets/content/ecdict.bin';
  static const _bucketCount = 512;
  static const _offsetTableSize = (_bucketCount + 1) * 4;
  static const _cachedBuckets = 8;
  static final _wordPattern = RegExp(r"^[a-z]+(?:['-][a-z]+)*$");

  final AssetBundle _bundle;
  final _buckets = <int, Map<String, dynamic>>{};
  Future<ByteData>? _pendingAsset;

  Future<WordLookupResult?> lookup(String word) async {
    final normalized = word
        .trim()
        .toLowerCase()
        .replaceAll(RegExp('[’‘]'), "'")
        .replaceAll('‑', '-');
    if (!_wordPattern.hasMatch(normalized)) return null;

    final pending = _pendingAsset ??= _bundle.load(_asset);
    final ByteData data;
    try {
      data = await pending;
    } catch (_) {
      if (identical(_pendingAsset, pending)) _pendingAsset = null;
      rethrow;
    }

    var entry = _read(data, normalized);
    if (entry is String) entry = _read(data, entry);
    if (entry is! List<dynamic>) return null;
    final phonetic = entry[0] as String;
    final senses = (entry[1] as List<dynamic>)
        .cast<List<dynamic>>()
        .map((row) {
          final part = row[0] as String;
          return WordSense(part.isEmpty ? null : part, row[1] as String);
        })
        .toList(growable: false);
    return WordLookupResult(
      word: normalized,
      phonetic: phonetic.isEmpty ? null : phonetic,
      meaningZh: senses.first.meaningZh,
      senses: senses,
    );
  }

  Object? _read(ByteData data, String word) {
    var index = 0;
    for (final code in word.codeUnits) {
      index = (index * 31 + code) % _bucketCount;
    }
    var bucket = _buckets.remove(index);
    if (bucket == null) {
      final start = data.getUint32(index * 4, Endian.little);
      final end = data.getUint32((index + 1) * 4, Endian.little);
      final payload = Uint8List.sublistView(
        data,
        _offsetTableSize + start,
        _offsetTableSize + end,
      );
      bucket =
          jsonDecode(utf8.decode(gzip.decode(payload))) as Map<String, dynamic>;
      if (_buckets.length >= _cachedBuckets) {
        _buckets.remove(_buckets.keys.first);
      }
    }
    _buckets[index] = bucket;
    return bucket[word];
  }
}
