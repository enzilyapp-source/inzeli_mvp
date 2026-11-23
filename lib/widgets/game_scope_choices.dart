import 'package:flutter/material.dart';
import '../state.dart';

/// Presentation only: callers keep the existing general/sponsor/dewanyah flow.
class GameScopeChoices extends StatelessWidget {
  const GameScopeChoices(
      {super.key,
      required this.app,
      required this.gameLabel,
      required this.dewanyahEnabled,
      required this.onGeneral,
      required this.onSponsor,
      required this.onDewanyah});
  final AppState app;
  final String gameLabel;
  final bool dewanyahEnabled;
  final VoidCallback onGeneral, onSponsor;
  final VoidCallback? onDewanyah;

  @override
  Widget build(BuildContext context) => Directionality(
      textDirection: app.isEnglish ? TextDirection.ltr : TextDirection.rtl,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 12),
        Text(app.tr(ar: 'اختر نوع القيم', en: 'Choose a game type'),
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(
            app.tr(
                ar: 'حدد نوع الغرفة للعبة $gameLabel',
                en: 'Choose a room type for $gameLabel'),
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Color(0xFFADC4D3), fontSize: 15, height: 1.5)),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 60, height: 1, color: const Color(0xFF87612B)),
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.diamond, size: 14, color: Color(0xFFFFB234))),
          Container(width: 60, height: 1, color: const Color(0xFF87612B)),
        ]),
        const SizedBox(height: 28),
        _ScopeChoiceCard(
            key: const ValueKey('scope-general'),
            slot: 0,
            highlighted: true,
            title: app.tr(ar: 'عام', en: 'General'),
            subtitle:
                app.tr(ar: 'غرفة مفتوحة للجميع', en: 'A room open to everyone'),
            onTap: onGeneral),
        const SizedBox(height: 16),
        _ScopeChoiceCard(
            key: const ValueKey('scope-sponsor'),
            slot: 1,
            title: app.tr(ar: 'سبونسرات', en: 'Sponsors'),
            subtitle: app.tr(
                ar: 'غرفة برعاية طرف داعم • قريبًا',
                en: 'A sponsored room • Coming soon'),
            onTap: onSponsor),
        const SizedBox(height: 16),
        _ScopeChoiceCard(
            key: const ValueKey('scope-dewanyah'),
            slot: 2,
            title: app.tr(ar: 'دواوين', en: 'Dewanyahs'),
            subtitle: dewanyahEnabled
                ? app.tr(
                    ar: 'غرفة خاصة لأصدقائك',
                    en: 'A private room for your friends')
                : app.tr(
                    ar: 'ما عندك دواوين لهاللعبة',
                    en: 'No dewanyahs for this game'),
            onTap: dewanyahEnabled ? onDewanyah : null),
        const SizedBox(height: 24),
      ]));
}

class _ScopeChoiceCard extends StatelessWidget {
  const _ScopeChoiceCard(
      {super.key,
      required this.slot,
      required this.title,
      required this.subtitle,
      required this.onTap,
      this.highlighted = false});
  final int slot;
  final String title, subtitle;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final small = box.maxWidth < 340;
        final artWidth = small ? 68.0 : 106.0;
        return Semantics(
            button: true,
            enabled: onTap != null,
            child: Opacity(
                opacity: onTap == null ? .60 : 1,
                child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(26),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                        decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF155B6B), Color(0xFF0E293E)]),
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(
                                color: highlighted
                                    ? const Color(0xFFFFB13F)
                                    : const Color(0xFF377684),
                                width: highlighted ? 2 : 1.3)),
                        child: InkWell(
                            onTap: onTap,
                            child: CustomPaint(
                                painter: const _ScopePattern(),
                                child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(minHeight: 132),
                                    child: Padding(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: small ? 12 : 16,
                                            vertical: 16),
                                        child: Row(
                                            textDirection: TextDirection.ltr,
                                            children: [
                                              ScopeChoiceArt(
                                                  slot: slot, width: artWidth),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                  child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .stretch,
                                                      children: [
                                                    Text(title,
                                                        textAlign:
                                                            TextAlign.right,
                                                        style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 23,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w900)),
                                                    const SizedBox(height: 7),
                                                    Text(subtitle,
                                                        textAlign:
                                                            TextAlign.right,
                                                        style: const TextStyle(
                                                            color: Color(
                                                                0xFFB4CDD8),
                                                            fontSize: 14,
                                                            height: 1.45)),
                                                  ])),
                                              const SizedBox(width: 12),
                                              Container(
                                                  width: 30,
                                                  height: 30,
                                                  decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: onTap == null
                                                          ? const Color(
                                                              0xFF54717C)
                                                          : const Color(
                                                              0xFFFFB234)),
                                                  child: const Icon(
                                                      Icons
                                                          .chevron_right_rounded,
                                                      color: Color(0xFF123344),
                                                      size: 26)),
                                            ])))))))));
      });
}

/// Crop the supplied transparent sheet at paint time. The source artwork stays
/// intact, and is decoded/cached once for the three cards (no image downloads).
class ScopeChoiceArt extends StatelessWidget {
  const ScopeChoiceArt({super.key, required this.slot, required this.width});
  final int slot;
  final double width;
  static const asset = 'lib/assets/room_scopes/scope_icons.png';
  static const _bounds = [
    Rect.fromLTWH(0, 0, 785, 724),
    Rect.fromLTWH(790, 0, 735, 724),
    Rect.fromLTWH(1550, 0, 622, 724)
  ];

  @override
  Widget build(BuildContext context) {
    final rect = _bounds[slot];
    final scale = width / rect.width;
    return ExcludeSemantics(
        child: SizedBox(
            width: width,
            height: rect.height * scale,
            child: ClipRect(
                child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: 2172 * scale,
                    maxWidth: 2172 * scale,
                    minHeight: 724 * scale,
                    maxHeight: 724 * scale,
                    child: Transform.translate(
                        offset: Offset(-rect.left * scale, 0),
                        child: Image.asset(asset,
                            width: 2172 * scale,
                            height: 724 * scale,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                            cacheWidth: 1304))))));
  }
}

class _ScopePattern extends CustomPainter {
  const _ScopePattern();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6AB8C0).withValues(alpha: .10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (double x = -12; x < size.width; x += 26) {
      for (double y = -8; y < size.height; y += 26) {
        if (x > 38 && x < size.width - 38) continue;
        canvas.drawPath(
            Path()
              ..moveTo(x, y - 10)
              ..lineTo(x + 10, y)
              ..lineTo(x, y + 10)
              ..lineTo(x - 10, y)
              ..close(),
            paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScopePattern oldDelegate) => false;
}
