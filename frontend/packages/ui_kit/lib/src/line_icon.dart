import 'package:flutter/material.dart';

/// The design's line icons: SVG path data on a 24×24 grid, stroked with round caps and joins.
/// Draws M/L/H/V/C/S/A/Z (upper = absolute, lower = relative) — all the designs use; no SVG package needed.
class LineIcon extends StatelessWidget {
  const LineIcon(this.d, {super.key, this.size = 20, this.color, this.stroke = 1.7, this.semanticLabel});

  final String d;
  final double size;
  final Color? color;
  final double stroke;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color ?? Colors.black;
    final icon = CustomPaint(size: Size.square(size), painter: _LinePainter(svgPath(d), c, stroke));
    return semanticLabel == null ? ExcludeSemantics(child: icon) : Semantics(label: semanticLabel, child: icon);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.path, this.color, this.stroke);

  final Path path;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.path != path || o.color != color || o.stroke != stroke;
}

final _cache = <String, Path>{};

/// Parses SVG path data into a [Path] (cached).
Path svgPath(String d) => _cache[d] ??= _parse(d);

Path _parse(String d) {
  final p = Path();
  var i = 0;
  String? cmd;
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
  double? cx2, cy2; // last cubic control point, for S

  void skip() {
    while (i < d.length && (d[i] == ' ' || d[i] == ',' || d[i] == '\n')) {
      i++;
    }
  }

  double numArg() {
    skip();
    final start = i;
    if (i < d.length && (d[i] == '-' || d[i] == '+')) i++;
    var dot = false;
    while (i < d.length) {
      final ch = d[i];
      if (ch == '.') {
        if (dot) break;
        dot = true;
      } else if (ch.codeUnitAt(0) < 48 || ch.codeUnitAt(0) > 57) {
        break;
      }
      i++;
    }
    return double.parse(d.substring(start, i));
  }

  bool flag() {
    skip();
    return d[i++] == '1';
  }

  bool hasNumber() {
    skip();
    return i < d.length && RegExp(r'[0-9.\-+]').hasMatch(d[i]);
  }

  while (i < d.length) {
    skip();
    if (i >= d.length) break;
    if (RegExp(r'[A-Za-z]').hasMatch(d[i])) cmd = d[i++];
    final c = cmd!;
    final rel = c == c.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    var cubic = false;
    switch (c.toUpperCase()) {
      case 'M':
        x = ox + numArg();
        y = oy + numArg();
        p.moveTo(x, y);
        (sx, sy) = (x, y);
        cmd = rel ? 'l' : 'L'; // further pairs are line-tos
      case 'L':
        x = ox + numArg();
        y = oy + numArg();
        p.lineTo(x, y);
      case 'H':
        x = ox + numArg();
        p.lineTo(x, y);
      case 'V':
        y = oy + numArg();
        p.lineTo(x, y);
      case 'C':
        final x1 = ox + numArg(), y1 = oy + numArg(), x2 = ox + numArg(), y2 = oy + numArg();
        x = ox + numArg();
        y = oy + numArg();
        p.cubicTo(x1, y1, x2, y2, x, y);
        (cx2, cy2, cubic) = (x2, y2, true);
      case 'S':
        final x1 = cx2 == null ? x : 2 * x - cx2!, y1 = cy2 == null ? y : 2 * y - cy2!;
        final x2 = ox + numArg(), y2 = oy + numArg();
        x = ox + numArg();
        y = oy + numArg();
        p.cubicTo(x1, y1, x2, y2, x, y);
        (cx2, cy2, cubic) = (x2, y2, true);
      case 'A':
        final rx = numArg(), ry = numArg(), rot = numArg();
        final large = flag(), sweep = flag();
        x = ox + numArg();
        y = oy + numArg();
        p.arcToPoint(Offset(x, y), radius: Radius.elliptical(rx, ry), rotation: rot, largeArc: large, clockwise: sweep);
      case 'Z':
        p.close();
        (x, y) = (sx, sy);
        cmd = null;
      default:
        throw FormatException('Unsupported SVG command $c in $d');
    }
    if (!cubic) (cx2, cy2) = (null, null);
    if (cmd == null && i < d.length && hasNumber()) throw FormatException('Number after Z in $d');
  }
  return p;
}

/// Icon path data from the design files (24×24, stroke 1.7–2.2).
abstract final class DIcons {
  static const house = 'M3 11l9-7 9 7M5 10v10h14V10M10 20v-6h4v6';
  static const dashboard = 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z';
  static const properties = 'M4 21V5l8-2v18M12 8l8 2v11M3 21h18';
  static const building = 'M4 21V5l8-2v18M12 8l8 2v11M3 21h18M7 8h2M7 12h2M7 16h2M15 13h2M15 17h2';
  static const flats = 'M3 21h18M5 21V7h14v14M9 11h2M13 11h2M9 15h2M13 15h2';
  static const occupants = 'M9 11.5a3.5 3.5 0 100-7 3.5 3.5 0 000 7zM3 20c0-3.3 2.7-6 6-6s6 2.7 6 6M16 4.5a3.5 3.5 0 010 7M21 20c0-2.6-1.6-4.8-4-5.6';
  static const person = 'M9 11.5a3.5 3.5 0 100-7 3.5 3.5 0 000 7zM3 20c0-3.3 2.7-6 6-6s6 2.7 6 6';
  static const invoices = 'M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6';
  static const payments = 'M3 6h18v13H3zM3 10h18M7 15h3';
  static const expenses = 'M12 3v18M17 7H9.5a2.5 2.5 0 000 5h5a2.5 2.5 0 010 5H6';
  static const complaints = 'M14.7 6.3a4 4 0 00-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 005.4-5.4l-2.5 2.5-2.4-.6-.6-2.4z';
  static const notices = 'M4 10v4h3l6 4V6L7 10zM17 9a4 4 0 010 6';
  static const reports = 'M4 20V10M10 20V4M16 20v-7M21 20H3';
  static const settings = 'M12 15a3 3 0 100-6 3 3 0 000 6zM12 2v3M12 19v3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M2 12h3M19 12h3M4.9 19.1L7 17M17 7l2.1-2.1';
  static const help = 'M12 21a9 9 0 100-18 9 9 0 000 18zM9.5 9.5a2.5 2.5 0 114 2c-.9.6-1.5 1.1-1.5 2.2M12 17h.01';
  static const logout = 'M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10';
  static const phone = 'M9 3h6a2 2 0 012 2v14a2 2 0 01-2 2H9a2 2 0 01-2-2V5a2 2 0 012-2zM11 18h2';
  static const search = 'M18 11a7 7 0 11-14 0 7 7 0 0114 0zM20 20l-3.5-3.5';
  static const mail = 'M5 5h14a2 2 0 012 2v10a2 2 0 01-2 2H5a2 2 0 01-2-2V7a2 2 0 012-2zM3 7l9 6 9-6';
  static const bell = 'M6 16V11a6 6 0 0112 0v5l2 2H4zM10 20a2 2 0 004 0';
  static const chevronDown = 'M6 9l6 6 6-6';
  static const chevronRight = 'M9 6l6 6-6 6';
  static const plus = 'M12 5v14M5 12h14';
  static const arrowUpRight = 'M7 17L17 7M8 7h9v9';
  static const refresh = 'M4 12a8 8 0 0114-5.3L20 9M20 4v5h-5';
  static const renew = 'M4 12a8 8 0 0114-5.3L20 9M20 4v5h-5M20 12a8 8 0 01-14 5.3L4 15M4 20v-5h5';
  static const water = 'M12 3s6 6.5 6 11a6 6 0 01-12 0c0-4.5 6-11 6-11z';
  static const bolt = 'M13 3L5 14h6l-1 7 8-11h-6z';
  static const lift = 'M8 3h8a2 2 0 012 2v14a2 2 0 01-2 2H8a2 2 0 01-2-2V5a2 2 0 012-2zM10 7h4';
  static const home = 'M4 20h16M6 20V9l6-5 6 5v11';
  static const check = 'M5 12l5 5 9-10';
  static const close = 'M6 6l12 12M18 6L6 18';
  static const upload = 'M12 16V4M7 9l5-5 5 5M4 20h16';
  static const download = 'M12 4v11M7 10l5 5 5-5M5 20h14';
  static const arrowUp = 'M12 19V5M5 12l7-7 7 7';
  static const file = 'M14 3H6v18h12V7zM14 3v4h4';
  static const attach = 'M21 12l-8.5 8.5a5 5 0 01-7-7L14 5a3.3 3.3 0 014.7 4.7L10 18.3a1.7 1.7 0 01-2.3-2.3L15 8.6';
  static const link = 'M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1';
  static const clock = 'M12 8v4l3 2M12 21a9 9 0 100-18 9 9 0 000 18z';
  static const warning = 'M12 8v5M12 16h.01M10.3 3.9L2 18a2 2 0 001.7 3h16.6a2 2 0 001.7-3L13.7 3.9a2 2 0 00-3.4 0z';
  static const chat = 'M4 5h16v11H8l-4 4z';
}
