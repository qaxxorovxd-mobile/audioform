import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../core/theme.dart';

/// Scrolling live level meter for the recorder (newest sample on the right
/// edge of the playhead, history scrolling to the left).
class LiveWaveform extends StatelessWidget {
  LiveWaveform({super.key, required this.levels, this.color});
  final List<double> levels;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.red;
    return RepaintBoundary(
        child: CustomPaint(painter: _LivePainter(levels, color), size: Size.infinite),
      );
  }
}

class _LivePainter extends CustomPainter {
  _LivePainter(this.levels, this.color);
  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const barW = 3.0;
    const gap = 3.0;
    final mid = size.height / 2;
    final head = size.width * 0.62;
    final maxBars = (head / (barW + gap)).floor();
    final start = math.max(0, levels.length - maxBars);
    final paint = Paint()..strokeCap = StrokeCap.round..strokeWidth = barW;

    // Upcoming dotted baseline (right of playhead).
    final dot = Paint()..color = color.withValues(alpha: 0.35);
    for (var x = head + 8; x < size.width; x += 8) {
      canvas.drawCircle(Offset(x, mid), 1.6, dot);
    }

    for (var i = start; i < levels.length; i++) {
      final x = head - (levels.length - i) * (barW + gap) + barW / 2;
      final age = (levels.length - i) / maxBars;
      final h = math.max(3.0, levels[i] * (size.height * 0.9));
      paint.color = Color.lerp(color, color.withValues(alpha: 0.35), age.clamp(0, 1))!;
      canvas.drawLine(Offset(x, mid - h / 2), Offset(x, mid + h / 2), paint);
    }

    // Playhead.
    final ph = Paint()
      ..color = color
      ..strokeWidth = 2;
    canvas.drawLine(Offset(head + 3, 6), Offset(head + 3, size.height - 6), ph);
    canvas.drawCircle(Offset(head + 3, 6), 4, ph);
    canvas.drawCircle(Offset(head + 3, size.height - 6), 4, ph);
  }

  @override
  bool shouldRepaint(_LivePainter old) => true;
}

/// Static waveform with playback progress; tap/drag to seek.
class SeekWaveform extends StatelessWidget {
  const SeekWaveform({
    super.key,
    required this.peaks,
    required this.progress,
    required this.onSeek,
    this.height = 44,
  });

  final List<double> peaks;
  final double progress;
  final ValueChanged<double> onSeek;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          void seek(Offset p) => onSeek((p.dx / c.maxWidth).clamp(0, 1));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => seek(d.localPosition),
            onHorizontalDragUpdate: (d) => seek(d.localPosition),
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: CustomPaint(painter: _SeekPainter(peaks, progress)),
            ),
          );
        },
      );
}

class _SeekPainter extends CustomPainter {
  _SeekPainter(this.peaks, this.progress);
  final List<double> peaks;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const barW = 3.0;
    const gap = 2.2;
    final n = (size.width / (barW + gap)).floor();
    final mid = size.height / 2;
    final played = Paint()
      ..shader = AppColors.brandGradient.createShader(Offset.zero & size)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barW;
    final rest = Paint()
      ..color = AppColors.tertiary.withValues(alpha: 0.55)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = barW;
    for (var i = 0; i < n; i++) {
      double v;
      if (peaks.isEmpty) {
        v = 0.18 + 0.12 * math.sin(i * 0.7).abs();
      } else {
        final idx = (i * peaks.length / n).floor().clamp(0, peaks.length - 1);
        v = peaks[idx];
      }
      final h = math.max(3.0, v * size.height);
      final x = i * (barW + gap) + barW / 2;
      canvas.drawLine(Offset(x, mid - h / 2), Offset(x, mid + h / 2),
          (x / size.width) <= progress ? played : rest);
    }
  }

  @override
  bool shouldRepaint(_SeekPainter old) => old.progress != progress || old.peaks != peaks;
}

/// Tiny decorative waveform used in list rows.
class MiniWave extends StatelessWidget {
  MiniWave({super.key, required this.peaks, this.color});
  final List<double> peaks;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    return CustomPaint(
        size: const Size(46, 20),
        painter: _MiniPainter(peaks, color),
      );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.peaks, this.color);
  final List<double> peaks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 9;
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    for (var i = 0; i < n; i++) {
      double v;
      if (peaks.isEmpty) {
        v = const [0.25, 0.45, 0.7, 1.0, 0.6, 0.85, 0.5, 0.35, 0.2][i];
      } else {
        final idx = (i * peaks.length / n).floor().clamp(0, peaks.length - 1);
        v = peaks[idx].clamp(0.15, 1.0);
      }
      final x = i * (size.width / (n - 1));
      final h = v * size.height;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(_MiniPainter old) => old.peaks != peaks || old.color != color;
}
