import 'package:flutter/material.dart';

import '../../theme/web_palette.dart';

/// Opaque [Material] card so ListTile/SwitchListTile ink is visible.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: WebPalette.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: WebPalette.border),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (margin == null) return card;
    return Padding(padding: margin!, child: card);
  }
}
