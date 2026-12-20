import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/app_state.dart';

/// Gives the widget tree access to [AppState] and rebuilds on change.
class AppScope extends InheritedNotifier<Listenable> {
  AppScope({super.key, required this.state, required super.child})
      : super(notifier: state.changes);

  final AppState state;

  /// Rebuilds the caller whenever recordings, settings or models change.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.state;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.state;
}

void haptic(BuildContext context, [HapticKind kind = HapticKind.light]) {
  final s = AppScope.read(context).settings;
  if (!s.haptics) return;
  switch (kind) {
    case HapticKind.light:
      HapticFeedback.lightImpact();
    case HapticKind.medium:
      HapticFeedback.mediumImpact();
    case HapticKind.heavy:
      HapticFeedback.heavyImpact();
    case HapticKind.selection:
      HapticFeedback.selectionClick();
  }
}

enum HapticKind { light, medium, heavy, selection }

/// iOS 18-style press feedback: springy scale-down + dim.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
    this.haptics = HapticKind.light,
    this.dim = true,
    this.disabledOpacity = 1.0,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final HapticKind? haptics;
  final bool dim;

  /// Opacity when neither [onTap] nor [onLongPress] is set (buttons fade, cards don't).
  final double disabledOpacity;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    reverseDuration: const Duration(milliseconds: 420),
  );

  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOut,
    reverseCurve: const ElasticOutCurve(0.85).flipped,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _enabled ? (_) => _c.forward() : null,
      onTapUp: _enabled ? (_) => _c.reverse() : null,
      onTapCancel: _enabled ? () => _c.reverse() : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptics != null) haptic(context, widget.haptics!);
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              _c.reverse();
              haptic(context, HapticKind.medium);
              widget.onLongPress!();
            },
      child: AnimatedBuilder(
        animation: _a,
        builder: (context, child) {
          final t = _a.value;
          return Transform.scale(
            scale: 1 - (1 - widget.scale) * t,
            child: Opacity(opacity: widget.dim ? 1 - 0.18 * t.clamp(0, 1) : 1, child: child),
          );
        },
        child: Opacity(opacity: _enabled ? 1 : widget.disabledOpacity, child: widget.child),
      ),
    );
  }
}

/// Large pill button (iOS 18 filled / tinted styles).
class AppButton extends StatelessWidget {
  AppButton({
    super.key,
    required this.label,
    this.onTap,
    this.color,
    this.tinted = false,
    this.icon,
    this.height = 54,
    this.expand = true,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool tinted;
  final IconData? icon;
  final double height;
  final bool expand;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    final fg = tinted ? color : CupertinoColors.white;
    final bg = tinted ? color.withValues(alpha: 0.12) : color;
    return Pressable(
      onTap: loading ? null : onTap,
      disabledOpacity: loading ? 1 : 0.4,
      child: Container(
        height: height,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(horizontal: 22),
        decoration: ShapeDecoration(
          color: bg,
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(height * 0.32)),
          shadows: tinted
              ? null
              : [BoxShadow(color: color.withValues(alpha: 0.28), blurRadius: 16, offset: Offset(0, 6))],
        ),
        alignment: Alignment.center,
        child: loading
            ? CupertinoActivityIndicator(color: fg)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, color: fg, size: 20), SizedBox(width: 8)],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.headline.copyWith(color: fg)),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Small capsule button used inside cards.
class PillButton extends StatelessWidget {
  PillButton({
    super.key,
    required this.label,
    this.onTap,
    this.color,
    this.filled = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    final fg = filled ? CupertinoColors.white : color;
    return Pressable(
      onTap: onTap,
      scale: 0.92,
      disabledOpacity: 0.4,
      child: Container(
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: 14),
        decoration: ShapeDecoration(
          color: filled ? color : color.withValues(alpha: 0.12),
          shape: StadiumBorder(),
        ),
        alignment: Alignment.center,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 15, color: fg), SizedBox(width: 5)],
          Text(label, style: AppText.subhead.copyWith(color: fg, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// Round icon button (glyph on a soft circle).
class CircleIconButton extends StatelessWidget {
  CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 36,
    this.color,
    this.background,
    this.iconSize,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final Color? background;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    return Pressable(
        onTap: onTap,
        scale: 0.88,
        disabledOpacity: 0.35,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: background ?? color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: iconSize ?? size * 0.5, color: color),
        ),
      );
  }
}

/// iOS "inset grouped" section.
class Section extends StatelessWidget {
  const Section({super.key, this.header, this.footer, required this.children});

  final String? header;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(Container(
          margin: const EdgeInsets.only(left: 58),
          height: 0.5,
          color: AppColors.separator,
        ));
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
              child: Text(header!.toUpperCase(), style: AppText.footnote),
            ),
          ClipRSuperellipse(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(color: AppColors.card, child: Column(children: rows)),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 7, 16, 0),
              child: Text(footer!, style: AppText.footnote),
            ),
        ],
      ),
    );
  }
}

/// Coloured rounded square glyph like iOS Settings.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, this.color, {super.key, this.size = 30});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: ShapeDecoration(
          color: color,
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(size * 0.26)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: CupertinoColors.white, size: size * 0.6),
      );
}

class SettingsRow extends StatefulWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.leading,
    this.value,
    this.trailing,
    this.onTap,
    this.chevron = true,
    this.titleColor,
  });

  final String title;
  final Widget? leading;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final Color? titleColor;

  @override
  State<SettingsRow> createState() => _SettingsRowState();
}

class _SettingsRowState extends State<SettingsRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              haptic(context, HapticKind.selection);
              widget.onTap!();
            },
      child: AnimatedContainer(
        duration: Duration(milliseconds: _down ? 0 : 260),
        color: _down ? AppColors.cardPressed : AppColors.card,
        constraints: BoxConstraints(minHeight: 52),
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          if (widget.leading != null) ...[widget.leading!, SizedBox(width: 14)],
          Expanded(
            child: Text(widget.title,
                style: AppText.body.copyWith(color: widget.titleColor ?? AppColors.label)),
          ),
          if (widget.value != null)
            Padding(
              padding: EdgeInsets.only(left: 8),
              child: Text(widget.value!, style: AppText.body.copyWith(color: AppColors.secondary)),
            ),
          if (widget.trailing != null) Padding(padding: EdgeInsets.only(left: 8), child: widget.trailing!),
          if (widget.chevron && widget.onTap != null) ...[
            SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_forward, size: 17, color: AppColors.tertiary),
          ],
        ]),
      ),
    );
  }
}

/// Circular determinate progress (iOS download ring).
class ProgressRing extends StatelessWidget {
  ProgressRing({super.key, required this.value, this.size = 30, this.color, this.child});
  final double value;
  final double size;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    return TweenAnimationBuilder<double>(
        tween: Tween(end: value),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        builder: (context, v, _) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(v, color),
            child: Center(child: child),
          ),
        ),
      );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(r, 0, math.pi * 2, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color.withValues(alpha: 0.16));
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v.clamp(0, 1), false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color;
}

/// Thin linear progress bar.
class ProgressBar extends StatelessWidget {
  ProgressBar({super.key, required this.value, this.color, this.height = 4});
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    return ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: color.withValues(alpha: 0.14))),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0, 1)),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: Container(
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
                ),
              ),
            ),
          ]),
        ),
      );
  }
}

/// The app mark (icon bars), drawn vectorially so it's crisp at any size.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 96, this.animate = false, this.tile = true});
  final double size;
  final bool animate;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    final mark = animate
        ? _AnimatedBars(size: size, tile: tile)
        : CustomPaint(size: Size.square(size), painter: BrandPainter(1, tile: tile));
    return mark;
  }
}

class _AnimatedBars extends StatefulWidget {
  const _AnimatedBars({required this.size, required this.tile});
  final double size;
  final bool tile;

  @override
  State<_AnimatedBars> createState() => _AnimatedBarsState();
}

class _AnimatedBarsState extends State<_AnimatedBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: BrandPainter(1, phase: _c.value, tile: widget.tile),
        ),
      );
}

class BrandPainter extends CustomPainter {
  BrandPainter(this.scale, {this.phase, this.tile = true});
  final double scale;
  final double? phase;
  final bool tile;

  // Geometry in a 1024 grid, refined from the original icon.
  static const bars = <(double cx, double w, double h)>[
    (136, 64, 97),
    (242, 68, 187),
    (365, 96, 353),
    (512, 104, 554),
    (659, 96, 321),
    (782, 68, 168),
    (888, 64, 90),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 1024;
    canvas.save();
    canvas.scale(s);
    if (tile) {
      final rr = RSuperellipse.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 1024, 1024), const Radius.circular(232));
      canvas.drawShadow(Path()..addRSuperellipse(rr), const Color(0x2E3D5AFE), 22, false);
      canvas.drawRSuperellipse(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFF3F4FD)],
          ).createShader(const Rect.fromLTWH(0, 0, 1024, 1024)),
      );
      canvas.save();
      canvas.clipRSuperellipse(rr);
      final wave = Path()
        ..moveTo(170, 1024)
        ..cubicTo(330, 860, 560, 800, 760, 660)
        ..cubicTo(900, 560, 980, 420, 1024, 300)
        ..lineTo(1024, 1024)
        ..close();
      canvas.drawPath(wave, Paint()..color = const Color(0x5ADDE1FA));
      canvas.restore();
    }
    final shader = const LinearGradient(
      begin: Alignment(-0.8, -1),
      end: Alignment(0.8, 1),
      colors: [Color(0xFF1E9BFF), Color(0xFF3B5BFE), Color(0xFF8B4DFF)],
      stops: [0, 0.55, 1],
    ).createShader(const Rect.fromLTWH(104, 235, 816, 554));
    final paint = Paint()..shader = shader;
    for (var i = 0; i < bars.length; i++) {
      final (cx, w, h0) = bars[i];
      var h = h0;
      if (phase != null) {
        final t = math.sin((phase! * 2 * math.pi) + i * 0.9);
        h = h0 * (0.72 + 0.28 * (t + 1) / 2) + 0;
      }
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 512), width: w, height: math.max(h, w)),
        Radius.circular(w / 2),
      );
      canvas.drawRRect(r, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BrandPainter old) => old.phase != phase;
}

/// Floating capsule toast (like iOS "Copied" HUD).
void showToast(BuildContext context, String text, {IconData icon = CupertinoIcons.checkmark_alt}) {
  final overlay = Overlay.of(context);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _Toast(text: text, icon: icon, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({required this.text, required this.icon, required this.onDone});
  final String text;
  final IconData icon;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    await _c.forward();
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 8;
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final t = Curves.easeOutBack.transform(_c.value);
            return Opacity(
              opacity: _c.value,
              child: Transform.translate(offset: Offset(0, -30 * (1 - t)), child: Transform.scale(scale: 0.9 + 0.1 * t, child: child)),
            );
          },
          child: Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: ShapeDecoration(
                color: Color(0xF21C1C1E),
                shape: StadiumBorder(),
                shadows: [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(widget.icon, color: CupertinoColors.white, size: 18),
                SizedBox(width: 8),
                Text(widget.text, style: AppText.subhead.copyWith(color: CupertinoColors.white, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small meter of 5 dots used for speed / accuracy.
class DotMeter extends StatelessWidget {
  DotMeter({super.key, required this.value, this.color});
  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AppColors.blue;
    return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 14,
              height: 5,
              margin: const EdgeInsets.only(right: 3),
              decoration: BoxDecoration(
                color: i < value ? color : color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      );
  }
}

/// Bottom-sheet style picker list with checkmarks (iOS).
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T value, String label, String? subtitle)> options,
  required T selected,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) {
      final maxH = MediaQuery.sizeOf(ctx).height * 0.72;
      return Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: ShapeDecoration(
          color: AppColors.cream,
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        ),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            Container(width: 36, height: 5, decoration: BoxDecoration(color: AppColors.fillStrong, borderRadius: BorderRadius.circular(3))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Text(title, style: AppText.headline),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Section(children: [
                  for (final o in options)
                    SettingsRow(
                      title: o.$2,
                      value: o.$3,
                      chevron: false,
                      trailing: o.$1 == selected
                          ? Icon(CupertinoIcons.checkmark_alt, color: AppColors.blue, size: 22)
                          : const SizedBox(width: 22),
                      onTap: () => Navigator.of(ctx).pop(o.$1),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      );
    },
  );
}

Future<bool> confirmDestructive(BuildContext context,
    {required String title, required String body, required String action, required String cancel}) async {
  final r = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
        CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return r ?? false;
}
