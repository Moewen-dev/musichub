import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Erkennungszeichen eines Dienstes (Spotify, Tidal), selbst gezeichnet,
/// damit keine Bilddateien oder Zusatzpakete nötig sind.
class ServiceLogo extends StatelessWidget {
  const ServiceLogo(this.service, {super.key, this.size = 28});

  final String service;
  final double size;

  @override
  Widget build(BuildContext context) {
    final painter = switch (service) {
      'spotify' => const _SpotifyPainter(),
      'tidal' => const _TidalPainter(),
      _ => null,
    };
    if (painter == null) return Icon(Icons.music_note, size: size, color: Hub.service(service));
    return SizedBox.square(dimension: size, child: CustomPaint(painter: painter));
  }
}

/// Grüner Kreis mit drei Schallbögen.
class _SpotifyPainter extends CustomPainter {
  const _SpotifyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, r, Paint()..color = Hub.spotify);
    final arc = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // Bögen von oben nach unten: breiter und dicker → schmaler und dünner.
    for (final (dy, width, stroke) in [(-0.30, 1.30, 0.17), (0.02, 1.05, 0.14), (0.30, 0.82, 0.11)]) {
      final w = r * width;
      final rect = Rect.fromCenter(center: c + Offset(0, r * dy + r * 0.32), width: w * 1.25, height: w * 0.7);
      arc.strokeWidth = r * stroke;
      canvas.drawArc(rect, math.pi * 1.15, math.pi * 0.7, false, arc);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Vier Rauten: drei nebeneinander, eine darunter in der Mitte.
class _TidalPainter extends CustomPainter {
  const _TidalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 4; // halbe Diagonale einer Raute
    final top = size.height / 2 - s / 2;
    final paint = Paint()..color = Hub.paper;
    void diamond(double cx, double cy) {
      canvas.drawPath(
        Path()
          ..moveTo(cx, cy - s)
          ..lineTo(cx + s, cy)
          ..lineTo(cx, cy + s)
          ..lineTo(cx - s, cy)
          ..close(),
        paint,
      );
    }

    final mid = size.width / 2;
    diamond(mid - 2 * s, top);
    diamond(mid, top);
    diamond(mid + 2 * s, top);
    diamond(mid, top + 2 * s);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
