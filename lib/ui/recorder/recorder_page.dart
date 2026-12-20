import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:record/record.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../services/store.dart';
import '../widgets/common.dart';
import '../widgets/waveform.dart';

/// Full-screen sheet that slides up with an iOS spring.
class RecorderRoute extends PageRouteBuilder<Recording> {
  RecorderRoute()
      : super(
          opaque: false,
          barrierColor: const Color(0x52000000),
          transitionDuration: const Duration(milliseconds: 520),
          reverseTransitionDuration: const Duration(milliseconds: 360),
          pageBuilder: (_, _, _) => const RecorderPage(),
          transitionsBuilder: (_, a, _, child) {
            final c = CurvedAnimation(parent: a, curve: AppMotion.spring, reverseCurve: Curves.easeInCubic);
            return SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(c),
              child: child,
            );
          },
        );
}

class RecorderPage extends StatefulWidget {
  const RecorderPage({super.key});

  @override
  State<RecorderPage> createState() => _RecorderPageState();
}

enum _Phase { starting, recording, paused, saving, denied }

class _RecorderPageState extends State<RecorderPage> with SingleTickerProviderStateMixin {
  final _rec = AudioRecorder();
  final _levels = <double>[];
  final _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker(_onTick);
  final _sw = Stopwatch();
  StreamSubscription<Amplitude>? _amp;
  _Phase _phase = _Phase.starting;
  String? _id;
  String? _path;
  late final String _title;

  @override
  void initState() {
    super.initState();
    final s = AppScope.read(context).settings;
    _title = L.t.recordingN(s.recordingCounter + 1);
    _start();
  }

  Future<void> _start() async {
    final app = AppScope.read(context);
    try {
      if (!await _rec.hasPermission()) {
        if (mounted) setState(() => _phase = _Phase.denied);
        return;
      }
      final (id, path) = await app.newRecordingTarget();
      _id = id;
      _path = path;
      await _rec.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: true,
          noiseSuppress: false,
          echoCancel: false,
        ),
        path: path,
      );
      _amp = _rec.onAmplitudeChanged(const Duration(milliseconds: 70)).listen((a) {
        if (_phase != _Phase.recording) return;
        final db = a.current.isFinite ? a.current : -60.0;
        final v = ((db + 52) / 52).clamp(0.0, 1.0);
        _levels.add(math.pow(v, 1.6).toDouble());
      });
      _sw.start();
      _ticker.start();
      if (mounted) {
        haptic(context, HapticKind.medium);
        setState(() => _phase = _Phase.recording);
      }
    } catch (_) {
      if (mounted) setState(() => _phase = _Phase.denied);
    }
  }

  void _onTick(Duration _) {
    _elapsed.value = _sw.elapsed;
  }

  Future<void> _togglePause() async {
    if (_phase == _Phase.recording) {
      await _rec.pause();
      _sw.stop();
      setState(() => _phase = _Phase.paused);
    } else if (_phase == _Phase.paused) {
      await _rec.resume();
      _sw.start();
      setState(() => _phase = _Phase.recording);
    }
  }

  Future<void> _done() async {
    if (_phase != _Phase.recording && _phase != _Phase.paused) return;
    setState(() => _phase = _Phase.saving);
    _sw.stop();
    final app = AppScope.read(context);
    final path = await _rec.stop() ?? _path;
    if (path == null || _id == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (!mounted) return;
    app.settings.nextRecordingNumber();
    // Downsample live levels into ~140 peaks for the player.
    final peaks = <double>[];
    if (_levels.isNotEmpty) {
      const n = 140;
      for (var i = 0; i < n; i++) {
        final a = i * _levels.length ~/ n;
        final b = math.max(a + 1, (i + 1) * _levels.length ~/ n);
        var m = 0.0;
        for (var j = a; j < b && j < _levels.length; j++) {
          m = math.max(m, _levels[j]);
        }
        peaks.add(m);
      }
    }
    final r = await app.addRecording(
      id: _id!,
      path: path,
      title: _title,
      source: RecSource.mic,
      durationMs: _sw.elapsedMilliseconds,
      peaks: peaks,
    );
    if (mounted) Navigator.pop(context, r);
  }

  Future<void> _cancel() async {
    if (_phase == _Phase.recording || _phase == _Phase.paused) {
      if (_sw.elapsed.inSeconds >= 3) {
        final ok = await confirmDestructive(context,
            title: L.t.discardTitle, body: '', action: L.t.discard, cancel: L.t.keepRecording);
        if (!ok) return;
      }
      await _rec.cancel();
      if (_path != null) {
        final f = File(_path!);
        if (await f.exists()) await f.delete();
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _amp?.cancel();
    _rec.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = L.t;
    final mq = MediaQuery.of(context);
    final recording = _phase == _Phase.recording;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Padding(
        padding: EdgeInsets.only(top: mq.padding.top + 10),
        child: ClipRSuperellipse(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          child: ColoredBox(
            color: AppColors.cream,
            child: Column(children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(color: AppColors.fillStrong, borderRadius: BorderRadius.circular(3)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
                child: Row(children: [
                  Expanded(child: Text(_title, style: AppText.title2)),
                  CircleIconButton(
                    icon: CupertinoIcons.xmark,
                    color: AppColors.secondary,
                    background: AppColors.fill,
                    size: 32,
                    onTap: _cancel,
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: _phase == _Phase.denied
                    ? _Denied(onClose: () => Navigator.pop(context))
                    : Column(children: [
                        // Waveform zone (tinted red like a live take).
                        Container(
                          height: 210,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: ShapeDecoration(
                            color: AppColors.redSoft,
                            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(26)),
                          ),
                          child: ClipRSuperellipse(
                            borderRadius: BorderRadius.circular(26),
                            child: ValueListenableBuilder(
                              valueListenable: _elapsed,
                              builder: (context, _, _) => LiveWaveform(levels: List.of(_levels)),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                          child: Row(children: [
                            _StatusDot(active: recording),
                            const SizedBox(width: 6),
                            Text(recording ? t.recording : (_phase == _Phase.paused ? t.paused : '…'),
                                style: AppText.footnote.copyWith(
                                    color: recording ? AppColors.red : AppColors.secondary,
                                    fontWeight: FontWeight.w600)),
                            const Spacer(),
                            Text('WAV · 16 kHz', style: AppText.caption),
                          ]),
                        ),
                        const Spacer(),
                        ValueListenableBuilder(
                          valueListenable: _elapsed,
                          builder: (context, d, _) {
                            final text = formatDuration(d, hundredths: true);
                            final dot = text.lastIndexOf('.');
                            return Text.rich(
                              TextSpan(children: [
                                TextSpan(text: text.substring(0, dot)),
                                TextSpan(
                                  text: text.substring(dot),
                                  style: TextStyle(color: AppColors.secondary),
                                ),
                              ]),
                              style: AppText.largeTitle.copyWith(
                                fontSize: 64,
                                fontWeight: FontWeight.w300,
                                letterSpacing: -1.5,
                                fontFeatures: AppText.tabular,
                              ),
                            );
                          },
                        ),
                        const Spacer(),
                        Padding(
                          padding: EdgeInsets.fromLTRB(28, 0, 28, 26 + mq.padding.bottom),
                          child: Row(children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: CupertinoButton(
                                  onPressed: _cancel,
                                  child: Text(t.cancel, style: AppText.body.copyWith(color: AppColors.label)),
                                ),
                              ),
                            ),
                            _PauseButton(
                              recording: recording,
                              busy: _phase == _Phase.starting || _phase == _Phase.saving,
                              onTap: _togglePause,
                            ),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: CupertinoButton(
                                  onPressed: (_phase == _Phase.recording || _phase == _Phase.paused) ? _done : null,
                                  child: Text(t.done,
                                      style: AppText.headline.copyWith(
                                          color: (_phase == _Phase.recording || _phase == _Phase.paused)
                                              ? AppColors.blue
                                              : AppColors.tertiary)),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.active});
  final bool active;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.active ? AppColors.red.withValues(alpha: 0.35 + 0.65 * _c.value) : AppColors.tertiary,
          ),
        ),
      );
}

/// Red button that morphs between pause bars (recording) and a record dot.
class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.recording, required this.busy, required this.onTap});
  final bool recording;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: busy ? null : onTap,
        scale: 0.86,
        haptics: HapticKind.medium,
        child: Container(
          width: 78,
          height: 78,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.red.withValues(alpha: 0.28), width: 3.5),
          ),
          child: AnimatedContainer(
            duration: AppMotion.medium,
            curve: AppMotion.snappy,
            decoration: BoxDecoration(
              color: AppColors.red,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: AppColors.red.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: busy
                ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                : AnimatedSwitcher(
                    duration: AppMotion.fast,
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: recording
                        ? const Icon(CupertinoIcons.pause_fill, key: ValueKey('p'), color: CupertinoColors.white, size: 30)
                        : const Icon(CupertinoIcons.mic_fill, key: ValueKey('r'), color: CupertinoColors.white, size: 28),
                  ),
          ),
        ),
      );
}

class _Denied extends StatelessWidget {
  const _Denied({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconTile(CupertinoIcons.mic_slash_fill, AppColors.red, size: 72),
          const SizedBox(height: 20),
          Text(L.t.micDenied, textAlign: TextAlign.center, style: AppText.callout),
          const SizedBox(height: 24),
          AppButton(label: L.t.ok, onTap: onClose, expand: false),
        ]),
      );
}
