import 'package:flutter/material.dart';

/// Render the supplied icon sheet without changing the original artwork.
class GoldAppIcon extends StatelessWidget {
  const GoldAppIcon({super.key, required this.slot, this.size = 32});
  final int slot;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: size,
      height: size,
      child: ClipRect(
          child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: size * 9,
              maxWidth: size * 9,
              minHeight: size * 5,
              maxHeight: size * 5,
              child: Transform.translate(
                  offset: Offset(-(slot % 9) * size, -(slot ~/ 9) * size),
                  child: Image.asset('lib/assets/ui/gold_icons.png',
                      width: size * 9,
                      height: size * 5,
                      fit: BoxFit.fill,
                      cacheWidth: 1774)))));
}
