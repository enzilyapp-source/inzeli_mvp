import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Use the actual pane width, not the device OS or full physical display.
/// Catalogs stay inside their parent scroll view while text can grow vertically.
class ResponsiveCatalogGrid extends StatelessWidget {
  const ResponsiveCatalogGrid(
      {super.key,
      required this.itemCount,
      required this.itemBuilder,
      this.minTileWidth = 96,
      this.minTileHeight = 108,
      this.aspectRatio = 1,
      this.maxColumns = 4});
  final int itemCount, maxColumns;
  final IndexedWidgetBuilder itemBuilder;
  final double minTileWidth, minTileHeight, aspectRatio;
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        final gap = width < 360 ? 8.0 : 12.0;
        final columns =
            ((width + gap) / (minTileWidth + gap)).floor().clamp(1, maxColumns);
        final tileWidth =
            math.max(1.0, (width - (columns - 1) * gap) / columns);
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final tileHeight = math.max(tileWidth / aspectRatio,
            minTileHeight + math.max(0.0, scale - 1) * 40);
        return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: itemCount,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                mainAxisExtent: tileHeight),
            itemBuilder: itemBuilder);
      });
}
