import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

abstract final class LocationLabel {
  static final RegExp _gpsSegmentPattern = RegExp(
    r'Area\s*\(\s*-?\d+(?:\.\d+)?\s*,\s*-?\d+(?:\.\d+)?\s*\)',
    caseSensitive: false,
  );
  static final RegExp _multiSpacePattern = RegExp(r'\s{2,}');
  static final RegExp _dupSeparatorPattern = RegExp(
    r'\s*([,•·|/\-])\s*(?:\1\s*)+',
  );
  static final RegExp _edgeSeparatorPattern = RegExp(
    r'^[\s,•·|/\-–—]+|[\s,•·|/\-–—]+$',
  );

  static String _stripGpsSegment(String rawLocation) {
    return rawLocation
        .replaceAll(_gpsSegmentPattern, ' ')
        .replaceAllMapped(
          _dupSeparatorPattern,
          (match) => match.group(1) == ',' ? ', ' : ' ${match.group(1)} ',
        )
        .replaceAll(_multiSpacePattern, ' ')
        .replaceAll(_edgeSeparatorPattern, '')
        .trim();
  }

  static bool isRawGps(String rawLocation) {
    final trimmed = rawLocation.trim();
    return _gpsSegmentPattern.hasMatch(trimmed) &&
        _stripGpsSegment(trimmed).isEmpty;
  }

  static String format(String rawLocation) {
    final trimmed = rawLocation.trim();
    if (trimmed.isEmpty) return 'Lokasi belum diisi';
    if (!_gpsSegmentPattern.hasMatch(trimmed)) return trimmed;
    final cleaned = _stripGpsSegment(trimmed);
    return cleaned.isEmpty ? 'Perkiraan lokasi GPS' : cleaned;
  }

  static IconData categoryIcon(String category, {String title = ''}) {
    final cat = category.toLowerCase();
    final t = title.toLowerCase();
    if (t.contains('macbook') ||
        t.contains('laptop') ||
        t.contains('notebook')) {
      return Icons.laptop_mac_rounded;
    }
    if (t.contains('iphone') ||
        t.contains('android') ||
        t.contains('ponsel') ||
        t.contains('handphone') ||
        RegExp(r'\bhp\b').hasMatch(t)) {
      return Icons.smartphone_rounded;
    }
    if (t.contains('charger') ||
        t.contains('kabel') ||
        t.contains('adapter') ||
        t.contains('powerbank')) {
      return Icons.power_outlined;
    }
    if (t.contains('earphone') ||
        t.contains('airpod') ||
        t.contains('tws') ||
        t.contains('headset')) {
      return Icons.headphones_rounded;
    }
    if (t.contains('dompet') || t.contains('wallet')) {
      return Icons.account_balance_wallet_outlined;
    }
    if (t.contains('ktm') ||
        t.contains('ktp') ||
        t.contains('sim') ||
        t.contains('kartu')) {
      return Icons.badge_outlined;
    }
    switch (cat) {
      case 'elektronik':
        return Icons.devices_other_rounded;
      case 'dokumen':
        return Icons.description_outlined;
      case 'kunci':
        return Icons.vpn_key_outlined;
      case 'pakaian':
        return Icons.checkroom_outlined;
      default:
        return Icons.inventory_2_outlined;
    }
  }

  static Color categoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'elektronik':
        return PraFindColors.blue;
      case 'dokumen':
        return PraFindColors.amber;
      case 'kunci':
        return PraFindColors.ink;
      case 'pakaian':
        return PraFindColors.green;
      default:
        return PraFindColors.blueDark;
    }
  }
}
