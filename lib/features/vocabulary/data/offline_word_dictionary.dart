import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../models/vocab_models.dart';

/// Each lookup decompresses at most two small buckets of the bundled lexicon.
class OfflineWordDictionary {
  OfflineWordDictionary({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const _asset = 'assets/content/ecdict.bin';
  static const _prefixAsset = 'assets/content/ecdict-prefix.bin';
  static const _bucketCount = 512;
  static const _letterCount = 26;
  static const _cachedBuckets = 8;
  static const _cachedLetters = 3;
  static final _wordPattern = RegExp(r"^[a-z]+(?:['-][a-z]+)*$");
  static final _prefixPattern = RegExp(r"^[a-z]+(?:['-][a-z]+)*['-]?$");

  final AssetBundle _bundle;
  final _buckets = <int, Map<String, dynamic>>{};
  final _letters = <int, ({List<String> sorted, List<String> common})>{};
  final _assets = <String, Future<ByteData>>{};

  Future<WordLookupResult?> lookup(String word) async {
    final normalized = _normalize(word);
    if (!_wordPattern.hasMatch(normalized)) return null;

    final data = await _load(_asset);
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

  /// Finds local prefix matches, with an exact match and common words first.
  Future<List<String>> suggest(String query, {int limit = 18}) async {
    final prefix = _normalize(query);
    if (limit <= 0 || !_prefixPattern.hasMatch(prefix)) return const [];

    final data = await _load(_prefixAsset);
    final index = prefix.codeUnitAt(0) - 'a'.codeUnitAt(0);
    var words = _letters.remove(index);
    if (words == null) {
      final rows = (_decodeBucket(data, index, _letterCount) as List)
          .cast<String>();
      words = (sorted: rows[0].split('\n'), common: rows[1].split('\n'));
      if (_letters.length >= _cachedLetters) {
        _letters.remove(_letters.keys.first);
      }
    }
    _letters[index] = words;

    final sorted = words.sorted;
    final first = _firstAtOrAfter(sorted, prefix);
    if (first == sorted.length || !sorted[first].startsWith(prefix)) {
      return const [];
    }

    final matches = <String>{if (sorted[first] == prefix) prefix};
    for (final word in words.common) {
      if (matches.length >= limit) break;
      if (word.startsWith(prefix)) matches.add(word);
    }
    for (var i = first; i < sorted.length && matches.length < limit; i++) {
      if (!sorted[i].startsWith(prefix)) break;
      matches.add(sorted[i]);
    }
    return matches.toList(growable: false);
  }

  static String _normalize(String word) => word
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[’‘]'), "'")
      .replaceAll('‑', '-');

  static int _firstAtOrAfter(List<String> words, String prefix) {
    var low = 0;
    var high = words.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (words[mid].compareTo(prefix) < 0) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  Future<ByteData> _load(String asset) async {
    final pending = _assets.putIfAbsent(asset, () => _bundle.load(asset));
    try {
      return await pending;
    } catch (_) {
      if (identical(_assets[asset], pending)) _assets.remove(asset);
      rethrow;
    }
  }

  Object? _decodeBucket(ByteData data, int index, int count) {
    final tableSize = (count + 1) * 4;
    final start = data.getUint32(index * 4, Endian.little);
    final end = data.getUint32((index + 1) * 4, Endian.little);
    final payload = Uint8List.sublistView(
      data,
      tableSize + start,
      tableSize + end,
    );
    return jsonDecode(utf8.decode(gzip.decode(payload)));
  }

  Object? _read(ByteData data, String word) {
    var index = 0;
    for (final code in word.codeUnits) {
      index = (index * 31 + code) % _bucketCount;
    }
    var bucket = _buckets.remove(index);
    if (bucket == null) {
      bucket = _decodeBucket(data, index, _bucketCount) as Map<String, dynamic>;
      if (_buckets.length >= _cachedBuckets) {
        _buckets.remove(_buckets.keys.first);
      }
    }
    _buckets[index] = bucket;
    return bucket[word];
  }
}
