import 'package:flutter/material.dart';

/// Wide layouts follow the Stitch desktop screens. Narrow layouts stay mobile.
abstract final class Breakpoints {
  static const desktop = 1024.0;

  static bool isDesktop(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= desktop;
  }
}
