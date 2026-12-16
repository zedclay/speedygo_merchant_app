import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Process-wide LRU for Merchant JWT media bytes (catalog thumbs, cover, logo).
///
/// Not used for onboarding/identity verification documents. Cleared on logout
/// and when [merchantMediaEpochProvider] bumps after an image replace.
class MerchantMediaByteCache {
  MerchantMediaByteCache({this.maxEntries = 96});

  final int maxEntries;
  final LinkedHashMap<String, Uint8List> _entries =
      LinkedHashMap<String, Uint8List>();

  int get length => _entries.length;

  Uint8List? operator [](String key) {
    final hit = _entries.remove(key);
    if (hit == null) {
      return null;
    }
    _entries[key] = hit;
    return hit;
  }

  void operator []=(String key, Uint8List bytes) {
    _entries.remove(key);
    _entries[key] = bytes;
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  void removeWhere(bool Function(String key) test) {
    final keys = _entries.keys.where(test).toList(growable: false);
    for (final key in keys) {
      _entries.remove(key);
    }
  }

  void clear() => _entries.clear();
}

final merchantMediaByteCacheProvider = Provider<MerchantMediaByteCache>((ref) {
  return MerchantMediaByteCache();
});

int? mediaDecodePx(double? logical, double devicePixelRatio) {
  if (logical == null || logical <= 0 || !logical.isFinite) {
    return null;
  }
  final px = (logical * devicePixelRatio).round();
  if (px <= 0) {
    return null;
  }
  return px.clamp(1, 4096);
}
