import 'dart:convert';
import 'dart:typed_data';

/// Cache LRU ringan untuk hasil decode foto Base64 (Data URL)
/// agar foto di daftar, grid, ringkasan, dan detail tidak berkedip saat di-scroll.
abstract final class ReportImageCache {
  static const int _maxEntries = 80;
  static final Map<String, Uint8List> _bytesCache = {};

  static bool isDataUrl(String path) =>
      path.startsWith('data:image/') && path.contains('base64,');

  /// Mengembalikan instance [Uint8List] yang sama untuk Data URL identik,
  /// sehingga Flutter ImageCache langsung hit tanpa blank frame saat rebuild.
  static Uint8List? decodeDataUrl(String path) {
    if (!isDataUrl(path)) return null;

    final cached = _bytesCache.remove(path);
    if (cached != null) {
      _bytesCache[path] = cached;
      return cached;
    }

    try {
      final base64Part = path
          .split('base64,')
          .last
          .replaceAll(RegExp(r'\s+'), '');
      final bytes = base64Decode(base64Part);
      if (_bytesCache.length >= _maxEntries) {
        _bytesCache.remove(_bytesCache.keys.first);
      }
      _bytesCache[path] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }
}
