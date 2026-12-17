import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Wordmark dua warna ("Pra" hijau hutan + "find" kuning amber) yang merujuk
/// langsung pada logo maskot berang-berang detektif PraFind.
class PraFindWordmark extends StatelessWidget {
  const PraFindWordmark({
    super.key,
    this.fontSize = 21,
    this.withStickerBacking = false,
    this.showUnderline = false,
    this.onDarkSurface = false,
  });

  final double fontSize;
  final bool withStickerBacking;
  final bool showUnderline;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final isDark = onDarkSurface || PraFindColors.isDark(context);
    final praColor = withStickerBacking
        ? PraFindColors.blue
        : (isDark ? const Color(0xFFD5F2E2) : PraFindColors.blue);

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'PraFind',
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Pra',
                  style: TextStyle(color: praColor),
                ),
                const TextSpan(
                  text: 'find',
                  style: TextStyle(color: PraFindColors.amber),
                ),
              ],
            ),
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              height: 1.0,
            ),
          ),
        ),
        if (showUnderline) ...[
          const SizedBox(height: 3),
          Container(
            width: fontSize * 2.2,
            height: 3,
            decoration: BoxDecoration(
              color: PraFindColors.amber,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ],
    );

    if (!withStickerBacking) return text;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize * 0.42,
        vertical: fontSize * 0.18,
      ),
      decoration: BoxDecoration(
        color: PraFindColors.canvas,
        borderRadius: BorderRadius.circular(fontSize * 0.55),
        border: Border.all(color: PraFindColors.blueDark, width: 1.6),
        boxShadow: [
          BoxShadow(
            color: PraFindColors.blueDark.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: text,
    );
  }
}

/// Bingkai stiker krem untuk menampilkan logo maskot PraFind agar selalu
/// kontras tajam baik di mode terang maupun mode gelap (forest pine).
class PraFindMascotBadge extends StatelessWidget {
  const PraFindMascotBadge({
    super.key,
    this.size = 44,
    this.circular = false,
    this.showRing = true,
  });

  final double size;
  final bool circular;
  final bool showRing;

  @override
  Widget build(BuildContext context) {
    final ringColor = PraFindColors.isDark(context)
        ? PraFindColors.amber.withValues(alpha: 0.65)
        : PraFindColors.blue.withValues(alpha: 0.22);

    final image = Image.asset(
      'assets/images/logo_prafind.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.search_rounded,
        size: size * 0.52,
        color: PraFindColors.blue,
      ),
    );

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: PraFindColors.canvas,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(size * 0.3),
        border: showRing ? Border.all(color: ringColor, width: 1.4) : null,
        boxShadow: [
          BoxShadow(
            color: PraFindColors.blueDark.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: circular
          ? ClipOval(child: image)
          : ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.22),
              child: image,
            ),
    );
  }
}

/// Pill status ringkas yang menyesuaikan kontras otomatis di mode terang/gelap.
class PraFindStatusPill extends StatelessWidget {
  const PraFindStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDark = PraFindColors.isDark(context);
    final bg = color.withValues(alpha: isDark ? 0.2 : 0.12);
    final border = color.withValues(alpha: isDark ? 0.38 : 0.24);
    final fg = isDark ? Color.lerp(color, Colors.white, 0.28)! : color;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w800,
              color: fg,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Wadah navigasi bawah mobile-first dengan efek frosted glass.
/// Pada layar desktop lebar (>= 600px), tampil mengambang rapi sebagai dock
/// proporsional mobile alih-alih melebar kosong ke tepi layar.
class PraFindFrostedDock extends StatelessWidget {
  const PraFindFrostedDock({
    super.key,
    required this.child,
    this.maxDesktopWidth = 520,
  });

  final Widget child;
  final double maxDesktopWidth;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    final isDark = PraFindColors.isDark(context);
    final bg = (isDark ? PraFindColors.darkSurface : PraFindColors.canvas)
        .withValues(alpha: isDark ? 0.86 : 0.88);
    final borderColor = PraFindColors.borderOf(context);
    final radius = isWide
        ? BorderRadius.circular(24)
        : const BorderRadius.vertical(top: Radius.circular(0));

    final dock = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: radius,
            border: isWide
                ? Border.all(color: borderColor, width: 1.1)
                : Border(top: BorderSide(color: borderColor, width: 1)),
            boxShadow: isWide
                ? [
                    BoxShadow(
                      color: (isDark ? Colors.black : PraFindColors.blueDark)
                          .withValues(alpha: isDark ? 0.35 : 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: SafeArea(top: false, child: child),
        ),
      ),
    );

    if (!isWide) return dock;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxDesktopWidth),
          child: dock,
        ),
      ),
    );
  }
}
