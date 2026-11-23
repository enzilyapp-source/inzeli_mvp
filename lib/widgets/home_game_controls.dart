import 'package:flutter/material.dart';
import '../state.dart';

/// Native cards keep text crisp and reflow with accessibility font sizes.
/// Only their layout changes; callers retain the existing room actions.
class RoomActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool primary;
  final TextDirection textDirection;
  final VoidCallback onTap;
  const RoomActionCard(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.icon,
      required this.onTap,
      this.primary = false,
      this.textDirection = TextDirection.rtl});

  @override
  Widget build(BuildContext context) => Directionality(
      textDirection: textDirection,
      child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: primary
                      ? const [Color(0xFFFFB343), Color(0xFFD77920)]
                      : const [Color(0xFF287F8D), Color(0xFF10334B)]),
              border: Border.all(
                  color: primary
                      ? const Color(0xFFFFD68C)
                      : const Color(0xFF5194A2),
                  width: 1.2),
            ),
            child: InkWell(
                onTap: onTap,
                child: Stack(children: [
                  PositionedDirectional(
                      start: -14,
                      bottom: -22,
                      child: ExcludeSemantics(
                          child: Icon(
                              primary
                                  ? Icons.sports_esports_outlined
                                  : Icons.qr_code_2,
                              size: 118,
                              color: Colors.white.withValues(alpha: .10)))),
                  Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 19),
                      child: Row(children: [
                        Icon(icon, color: Colors.white, size: 34),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                              Text(title,
                                  textAlign: TextAlign.start,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900)),
                              const SizedBox(height: 4),
                              Text(subtitle,
                                  textAlign: TextAlign.start,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      height: 1.4)),
                            ])),
                      ])),
                ])),
          )));
}

class GameCategoryStrip extends StatelessWidget {
  final AppState app;
  final List<String> categories;
  final String? selected;
  final ValueChanged<String> onSelected;
  const GameCategoryStrip(
      {super.key,
      required this.app,
      required this.categories,
      required this.selected,
      required this.onSelected});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.4
            ? 2
            : 3;
        final width = (box.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: categories.map((id) {
              final active = selected == id;
              final label = app.categoryLabel(id);
              final icon = id == 'رياضة'
                  ? Icons.sports_soccer
                  : id == 'جنجفة'
                      ? Icons.style_outlined
                      : Icons.casino_outlined;
              return SizedBox(
                  width: width,
                  child: Semantics(
                      selected: active,
                      button: true,
                      child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: Ink(
                              decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF1D6375),
                                        Color(0xFF0E253D)
                                      ]),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                      color: active
                                          ? const Color(0xFFFFB329)
                                          : const Color(0xFF438090),
                                      width: active ? 2 : 1)),
                              child: InkWell(
                                  key: ValueKey('category-$id'),
                                  onTap: () => onSelected(id),
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 16, horizontal: 6),
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(icon,
                                                size: 34,
                                                color: active
                                                    ? const Color(0xFFFFB329)
                                                    : Colors.white),
                                            const SizedBox(height: 9),
                                            Text(label,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                    fontSize: 14,
                                                    height: 1.3,
                                                    fontWeight: FontWeight.w800,
                                                    color: active
                                                        ? const Color(
                                                            0xFFFFB329)
                                                        : Colors.white)),
                                          ])))))));
            }).toList());
      });
}

class GameSectionHeading extends StatelessWidget {
  final String text;
  const GameSectionHeading(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(children: [
        const Expanded(child: Divider(color: Colors.white24)),
        const SizedBox(width: 12),
        // Reserve equal space on either side; a loose Flexible leaves the
        // short title off-center when the row has spare width.
        Expanded(
            flex: 3,
            child: Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800))),
        const SizedBox(width: 12),
        const Expanded(child: Divider(color: Colors.white24))
      ]));
}
