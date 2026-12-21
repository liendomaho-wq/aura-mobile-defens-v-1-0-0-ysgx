import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/aura_theme.dart';

class NeuralTelemetryWave extends StatefulWidget {
  final double height;
  final bool isActive;
  final String? label;

  const NeuralTelemetryWave({
    super.key,
    this.height = 140,
    this.isActive = true,
    this.label,
  });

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: const TextStyle(
              color: AuraTheme.cyanNeon,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
        ],
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return CustomPaint(
              size: Size(double.infinity, widget.height),
              painter: _SineWavePainter(
                _controller.value,
                isActive: widget.isActive,
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SineWavePainter extends CustomPainter {
  final double progress;
  final bool isActive;

  _SineWavePainter(this.progress, {required this.isActive});

  @override
  void paint(Canvas canvas, Size size) {
    final paintCyan = Paint()
      ..color = AuraTheme.cyanNeon.withAlpha(isActive ? 204 : 90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final paintPurple = Paint()
      ..color = AuraTheme.purpleNeural.withAlpha(isActive ? 153 : 70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final pathCyan = Path();
    final pathPurple = Path();

    final midY = size.height / 2;
    final phase = progress * 2 * math.pi;
    final ampCyan = isActive ? 20.0 : 5.0;
    final ampPurple = isActive ? 15.0 : 4.0;

    for (double x = 0; x <= size.width; x += 2) {
      final yCyan =
          midY + math.sin((x / size.width * 4 * math.pi) + phase) * ampCyan;
      final yPurple =
          midY + math.cos((x / size.width * 3 * math.pi) - phase) * ampPurple;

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

    final nodePaint = Paint()
      ..color = isActive ? AuraTheme.cyanNeon : AuraTheme.textMuted
      ..style = PaintingStyle.fill;

    for (int i = 1; i <= 4; i++) {
      final nodeX = (size.width / 5) * i;
      final nodeY =
          midY + math.sin((nodeX / size.width * 4 * math.pi) + phase) * ampCyan;
      canvas.drawCircle(Offset(nodeX, nodeY), 4, nodePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SineWavePainter oldDelegate) => true;
}
