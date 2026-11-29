import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/aura_theme.dart';

class NeuralTelemetryWave extends StatefulWidget {
  final double height;
  const NeuralTelemetryWave({super.key, this.height = 140});

  @override
  State<NeuralTelemetryWave> createState() => _NeuralTelemetryWaveState();
}

class _NeuralTelemetryWaveState extends State<NeuralTelemetryWave>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _SineWavePainter(_controller.value),
        );
      },
    );
  }
}

class _SineWavePainter extends CustomPainter {
  final double progress;
  _SineWavePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paintCyan = Paint()
      ..color = AuraTheme.cyanNeon.withOpacity(0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final paintPurple = Paint()
      ..color = AuraTheme.purpleNeural.withOpacity(0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final pathCyan = Path();
    final pathPurple = Path();

    final midY = size.height / 2;
    final phase = progress * 2 * math.pi;

    for (double x = 0; x <= size.width; x += 2) {
      final yCyan = midY + math.sin((x / size.width * 4 * math.pi) + phase) * 20;
      final yPurple = midY + math.cos((x / size.width * 3 * math.pi) - phase) * 15;

      if (x == 0) {
        pathCyan.moveTo(x, yCyan);
        pathPurple.moveTo(x, yPurple);
      } else {
        pathCyan.lineTo(x, yCyan);
        pathPurple.lineTo(x, yPurple);
      }
    }

    canvas.drawPath(pathPurple, paintPurple);
    canvas.drawPath(pathCyan, paintCyan);

    // Neural telemetry data nodes along the wave
    final nodePaint = Paint()
      ..color = AuraTheme.cyanNeon
      ..style = PaintingStyle.fill;

    for (int i = 1; i <= 4; i++) {
      final nodeX = (size.width / 5) * i;
      final nodeY = midY + math.sin((nodeX / size.width * 4 * math.pi) + phase) * 20;
      canvas.drawCircle(Offset(nodeX, nodeY), 4, nodePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SineWavePainter oldDelegate) => true;
}
