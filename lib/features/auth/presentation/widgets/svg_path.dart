import 'package:flutter/material.dart';

final _svgToken = RegExp(
  r'[MmLlHhVvCcSsZz]|[-+]?(?:\d*\.\d+|\d+)(?:[eE][-+]?\d+)?',
);

/// Parses the SVG path commands used by the Google "G" mark.
Path parseSvgPath(String source) {
  final tokens = _svgToken.allMatches(source).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  String? command;
  double cx = 0, cy = 0, sx = 0, sy = 0;
  double ctrlX = 0, ctrlY = 0;
  var cubic = false;

  bool isCommand(String token) {
    return token.length == 1 && RegExp(r'[A-Za-z]').hasMatch(token);
  }

  double read() {
    if (i >= tokens.length || isCommand(tokens[i])) {
      throw FormatException('SVG path ended inside $command');
    }
    return double.parse(tokens[i++]);
  }

  while (i < tokens.length) {
    if (isCommand(tokens[i])) {
      command = tokens[i];
      i++;
    }
    final op = command;
    if (op == null) {
      throw FormatException('SVG path is missing a command');
    }
    final rel = op == op.toLowerCase();
    switch (op.toUpperCase()) {
      case 'M':
        final x = read();
        final y = read();
        final nx = rel ? cx + x : x;
        final ny = rel ? cy + y : y;
        path.moveTo(nx, ny);
        cx = nx;
        cy = ny;
        sx = nx;
        sy = ny;
        command = rel ? 'l' : 'L';
        cubic = false;
      case 'L':
        final x = read();
        final y = read();
        cx = rel ? cx + x : x;
        cy = rel ? cy + y : y;
        path.lineTo(cx, cy);
        cubic = false;
      case 'H':
        final x = read();
        cx = rel ? cx + x : x;
        path.lineTo(cx, cy);
        cubic = false;
      case 'V':
        final y = read();
        cy = rel ? cy + y : y;
        path.lineTo(cx, cy);
        cubic = false;
      case 'C':
        final x1 = read();
        final y1 = read();
        final x2 = read();
        final y2 = read();
        final x = read();
        final y = read();
        final ax1 = rel ? cx + x1 : x1;
        final ay1 = rel ? cy + y1 : y1;
        final ax2 = rel ? cx + x2 : x2;
        final ay2 = rel ? cy + y2 : y2;
        final nx = rel ? cx + x : x;
        final ny = rel ? cy + y : y;
        path.cubicTo(ax1, ay1, ax2, ay2, nx, ny);
        ctrlX = ax2;
        ctrlY = ay2;
        cx = nx;
        cy = ny;
        cubic = true;
      case 'S':
        final x2 = read();
        final y2 = read();
        final x = read();
        final y = read();
        final ax1 = cubic ? (2 * cx) - ctrlX : cx;
        final ay1 = cubic ? (2 * cy) - ctrlY : cy;
        final ax2 = rel ? cx + x2 : x2;
        final ay2 = rel ? cy + y2 : y2;
        final nx = rel ? cx + x : x;
        final ny = rel ? cy + y : y;
        path.cubicTo(ax1, ay1, ax2, ay2, nx, ny);
        ctrlX = ax2;
        ctrlY = ay2;
        cx = nx;
        cy = ny;
        cubic = true;
      case 'Z':
        path.close();
        cx = sx;
        cy = sy;
        cubic = false;
        command = null;
      default:
        throw FormatException('Unsupported SVG command $op');
    }
  }
  return path;
}
