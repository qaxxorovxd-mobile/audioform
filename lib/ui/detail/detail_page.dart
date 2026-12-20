import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:audioplayers/audioplayers.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../services/app_state.dart';
import '../../services/catalog.dart';
import '../../services/store.dart';
import '../home/home_page.dart';
import '../settings/settings_page.dart';
import '../widgets/common.dart';
import '../widgets/waveform.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.id});
  final String id;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription>[];
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  double _rate = 1.0;
  int _tab = 0;
  bool _sourceReady = false;

  @override
  void initState() {
    super.initState();
    _subs.add(_player.onPositionChanged.listen((p) => setState(() => _pos = p)));
    _subs.add(_player.onDurationChanged.listen((d) {
      if (!mounted) return;
      setState(() => _dur = d);
      final app = AppScope.read(context);
      final r = app.byId(widget.id);
      if (r != null && r.durationMs == 0) app.setDuration(r, d.inMilliseconds);
    }));
    _subs.add(_player.onPlayerStateChanged.listen((s) => setState(() => _playing = s == PlayerState.playing)));
    _subs.add(_player.onPlayerComplete.listen((_) => setState(() {
          _playing = false;
          _pos = Duration.zero;
        })));
    _prepare();
  }

  Future<void> _prepare() async {
    final app = AppScope.read(context);
    final r = app.byId(widget.id);
    if (r == null) return;
    try {
      await _player.setAudioContext(AudioContext(
        iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
        android: const AudioContextAndroid(
          contentType: AndroidContentType.speech,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
        ),
      ));
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setSourceDeviceFile(app.store.audioPath(r));
      _sourceReady = true;
      final d = await _player.getDuration();
      if (d != null && mounted) setState(() => _dur = d);
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Duration get _total => _dur > Duration.zero ? _dur : (AppScope.read(context).byId(widget.id)?.duration ?? Duration.zero);

  Future<void> _toggle() async {
    if (!_sourceReady) await _prepare();
    if (_playing) {
      await _player.pause();
    } else {
      await _player.resume();
      await _player.setPlaybackRate(_rate);
    }
  }

  Future<void> _seek(Duration d) async {
    final total = _total;
    var t = d < Duration.zero ? Duration.zero : d;
    if (total > Duration.zero && t > total) t = total;
    setState(() => _pos = t);
    await _player.seek(t);
  }

  Future<void> _skip(int sec) => _seek(_pos + Duration(seconds: sec));

  Future<void> _cycleRate() async {
    const rates = [1.0, 1.25, 1.5, 2.0, 0.75];
    final i = rates.indexOf(_rate);
    setState(() => _rate = rates[(i + 1) % rates.length]);
    if (_playing) await _player.setPlaybackRate(_rate);
  }

  Future<void> _playSegment(Segment s) async {
    await _seek(Duration(milliseconds: (s.start * 1000).round()));
    if (!_playing) await _toggle();
  }

  Future<void> _more(Recording r) async {
    final app = AppScope.read(context);
    final t = L.t;
    final translation = _tab == 1;
    final segs = translation ? r.translation : r.segments;
    final hasText = segs.isNotEmpty;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          if (hasText) ...[
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: translation ? r.translationText : r.text));
                showToast(context, t.copied);
              },
              child: Text(t.copy),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                app.export(r, ExportFormat.txt, translation: translation);
              },
              child: Text(t.exportTxt),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                app.export(r, ExportFormat.srt, translation: translation);
              },
              child: Text(t.exportSrt),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                app.export(r, ExportFormat.vtt, translation: translation);
              },
              child: Text(t.exportVtt),
            ),
          ],
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              app.shareAudio(r);
            },
            child: Text(t.shareAudio),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              final name = await showRenameDialog(context, r.title);
              if (name != null) app.rename(r, name);
            },
            child: Text(t.rename),
          ),
          if (r.status == RecStatus.done || r.status == RecStatus.failed)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                _pickLanguageAndRun(r);
              },
              child: Text(t.transcribeAgain),
            ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await confirmDestructive(context,
                  title: t.deleteTitle, body: t.deleteBody, action: t.delete, cancel: t.cancel);
              if (ok && mounted) {
                await _player.stop();
                app.delete(r);
                if (mounted) Navigator.pop(context);
              }
            },
            child: Text(t.delete),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
      ),
    );
  }

  Future<void> _pickLanguageAndRun(Recording r) async {
    final app = AppScope.read(context);
    final picked = await showChoiceSheet<String>(
      context,
      title: L.t.speechLanguage,
      selected: r.language,
      options: [for (final (code, _) in speechLanguages) (code, speechLanguageName(code), null)],
    );
    if (picked == null) return;
    if (app.activeModel == null) {
      _goModels();
      return;
    }
    app.transcribe(r, language: picked);
  }

  void _goModels() {
    Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const ModelsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final r = app.byId(widget.id);
    if (r == null) return const CupertinoPageScaffold(child: SizedBox());
    final t = L.t;
    final total = _total;
    final progress = total.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final posSec = _pos.inMilliseconds / 1000;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final model = modelById(r.modelId);
    final lang = r.language.isNotEmpty ? r.language : r.detectedLanguage;

    return CupertinoPageScaffold(
      backgroundColor: AppColors.cream,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppColors.bar,
        border: null,
        previousPageTitle: t.recordingsTitle,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () {
              haptic(context, HapticKind.light);
              app.toggleFavorite(r);
            },
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              transitionBuilder: (c, a) => ScaleTransition(
                  scale: CurvedAnimation(parent: a, curve: AppMotion.snappy), child: c),
              child: Icon(
                r.favorite ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                key: ValueKey(r.favorite),
                color: r.favorite ? AppColors.red : AppColors.blue,
                size: 24,
              ),
            ),
          ),
          CupertinoButton(
            padding: const EdgeInsets.only(left: 6),
            onPressed: () => _more(r),
            child: const Icon(CupertinoIcons.ellipsis_circle, size: 25),
          ),
        ]),
      ),
      child: Stack(children: [
        CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    GestureDetector(
                      onTap: () async {
                        final name = await showRenameDialog(context, r.title);
                        if (name != null) app.rename(r, name);
                      },
                      child: Text(r.title, style: AppText.title1),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: Text(
                          [
                            '${formatDay(r.createdAt)}, ${formatTime(r.createdAt)}',
                            formatDuration(r.duration),
                            if (model != null) model.name.replaceAll('Whisper ', ''),
                            if (r.segments.isNotEmpty) '${r.text.split(RegExp(r'\s+')).length} ${t.words}',
                          ].join('  ·  '),
                          maxLines: 2,
                          style: AppText.footnote.copyWith(fontFeatures: AppText.tabular),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Chip(
                        icon: CupertinoIcons.globe,
                        text: lang.isEmpty ? t.autoDetect : speechLanguageName(lang),
                        onTap: r.status == RecStatus.processing ? null : () => _pickLanguageAndRun(r),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    CupertinoSlidingSegmentedControl<int>(
                      groupValue: _tab,
                      backgroundColor: AppColors.fill,
                      thumbColor: AppColors.card,
                      onValueChanged: (v) {
                        haptic(context, HapticKind.selection);
                        setState(() => _tab = v ?? 0);
                      },
                      children: {
                        0: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(t.transcription, style: AppText.subhead.copyWith(fontWeight: FontWeight.w600)),
                        ),
                        1: Text(t.translation, style: AppText.subhead.copyWith(fontWeight: FontWeight.w600)),
                      },
                    ),
                    const SizedBox(height: 16),
                  ]),
                ),
              ),
            ),
            ..._body(r, posSec),
            SliverToBoxAdapter(child: SizedBox(height: 190 + bottomInset)),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _PlayerPanel(
            peaks: r.peaks,
            progress: progress,
            position: _pos,
            total: total,
            playing: _playing,
            rate: _rate,
            onSeek: (v) => _seek(Duration(milliseconds: (total.inMilliseconds * v).round())),
            onToggle: _toggle,
            onBack: () => _skip(-15),
            onForward: () => _skip(15),
            onRate: _cycleRate,
            onExport: r.segments.isEmpty ? null : () => _more(r),
          ),
        ),
      ]),
    );
  }

  List<Widget> _body(Recording r, double posSec) {
    final app = AppScope.of(context);
    final t = L.t;
    final translation = _tab == 1;

    if (!translation) {
      final busy = r.status == RecStatus.processing;
      final segs = r.segments;
      final header = switch (r.status) {
        RecStatus.processing => _StatusCard(
            color: AppColors.blue,
            icon: null,
            title: t.transcribing,
            progress: r.progress,
            action: PillButton(label: t.stop, color: AppColors.red, onTap: () => app.cancel(r)),
          ),
        RecStatus.queued => _StatusCard(
            color: AppColors.orange,
            icon: CupertinoIcons.clock_fill,
            title: app.activeModel == null ? t.modelNeeded : t.waitingInQueue,
            action: app.activeModel == null
                ? PillButton(label: t.choose, onTap: _goModels)
                : PillButton(label: t.cancel, color: AppColors.secondary, onTap: () => app.cancel(r)),
          ),
        RecStatus.failed => _StatusCard(
            color: AppColors.red,
            icon: CupertinoIcons.exclamationmark_triangle_fill,
            title: t.failedBody,
            action: PillButton(label: t.retry, onTap: () => app.transcribe(r)),
          ),
        RecStatus.idle => _StatusCard(
            color: AppColors.blue,
            icon: CupertinoIcons.waveform,
            title: app.activeModel == null ? t.modelNeeded : t.notTranscribedBody,
            action: app.activeModel == null
                ? PillButton(label: t.choose, onTap: _goModels, filled: true)
                : PillButton(label: t.transcribe, filled: true, onTap: () => app.transcribe(r)),
          ),
        RecStatus.done => null,
      };
      return [
        if (header != null) SliverToBoxAdapter(child: header),
        if (r.status == RecStatus.done && segs.isEmpty)
          SliverToBoxAdapter(
            child: _Empty(icon: CupertinoIcons.waveform_path, text: t.noSpeech),
          ),
        _SegmentList(segs: segs, posSec: posSec, onTap: _playSegment, live: busy),
      ];
    }

    // Translation tab.
    final segs = r.translation;
    final translating = r.translating;
    return [
      if (translating)
        SliverToBoxAdapter(
          child: _StatusCard(
            color: AppColors.purple,
            icon: null,
            title: t.translateToEnglish,
            progress: r.progress,
            action: PillButton(label: t.stop, color: AppColors.red, onTap: () => app.cancel(r)),
          ),
        )
      else if (segs.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: ShapeDecoration(
                color: AppColors.card,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
                shadows: cardShadow,
              ),
              child: Column(children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: ShapeDecoration(
                    gradient: AppColors.brandGradient,
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  child: Icon(CupertinoIcons.globe, color: AppColors.white, size: 30),
                ),
                const SizedBox(height: 14),
                Text(t.translateToEnglish, style: AppText.title3, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(t.translationHint, style: AppText.subhead.copyWith(color: AppColors.secondary), textAlign: TextAlign.center),
                const SizedBox(height: 18),
                AppButton(
                  label: app.activeModel == null ? t.choose : t.translateToEnglish,
                  icon: CupertinoIcons.sparkles,
                  onTap: app.activeModel == null
                      ? _goModels
                      : (r.status == RecStatus.processing || r.status == RecStatus.queued || app.activeIsTranslation
                          ? null
                          : () => app.translate(r)),
                ),
              ]),
            ),
          ),
        ),
      _SegmentList(segs: segs, posSec: posSec, onTap: _playSegment, live: translating),
    ];
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: onTap != null ? AppColors.blueSoft : AppColors.fill,
        shape: const StadiumBorder(),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: onTap != null ? AppColors.blue : AppColors.secondary),
        const SizedBox(width: 5),
        Text(text,
            style: AppText.caption.copyWith(
              color: onTap != null ? AppColors.blue : AppColors.secondary,
              fontWeight: FontWeight.w600,
            )),
        if (onTap != null) ...[
          const SizedBox(width: 3),
          Icon(CupertinoIcons.chevron_down, size: 10, color: AppColors.blue),
        ],
      ]),
    );
    return onTap == null ? child : Pressable(onTap: onTap, scale: 0.94, child: child);
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.color, required this.icon, required this.title, this.progress, this.action});
  final Color color;
  final IconData? icon;
  final String title;
  final double? progress;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(
            color: AppColors.card,
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Column(children: [
            Row(children: [
              if (progress != null)
                ProgressRing(value: progress!, size: 32, color: color)
              else
                IconTile(icon ?? CupertinoIcons.info, color, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.subhead.copyWith(fontWeight: FontWeight.w600)),
                  if (progress != null)
                    Text('${(progress! * 100).round()}%',
                        style: AppText.caption.copyWith(color: color, fontFeatures: AppText.tabular)),
                ]),
              ),
              if (action != null) ...[const SizedBox(width: 8), action!],
            ]),
            if (progress != null) ...[
              const SizedBox(height: 12),
              ProgressBar(value: progress!, color: color),
            ],
          ]),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 20),
        child: Column(children: [
          Icon(icon, size: 44, color: AppColors.tertiary),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: AppText.callout.copyWith(color: AppColors.secondary)),
        ]),
      );
}

class _SegmentList extends StatelessWidget {
  const _SegmentList({required this.segs, required this.posSec, required this.onTap, required this.live});
  final List<Segment> segs;
  final double posSec;
  final ValueChanged<Segment> onTap;
  final bool live;

  @override
  Widget build(BuildContext context) {
    if (segs.isEmpty) return const SliverToBoxAdapter(child: SizedBox());
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: DecoratedSliver(
        decoration: const BoxDecoration(),
        sliver: SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          sliver: SliverList.builder(
            itemCount: segs.length,
            itemBuilder: (context, i) {
              final s = segs[i];
              final next = i + 1 < segs.length ? segs[i + 1].start : s.end;
              final active = posSec > 0 && posSec >= s.start && posSec < (next > s.end ? next : s.end);
              final isNew = live && i == segs.length - 1;
              Widget tile = GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(s),
                child: AnimatedContainer(
                  duration: AppMotion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 1),
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                  decoration: ShapeDecoration(
                    color: active ? AppColors.blueSoft : const Color(0x00000000),
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 52,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          formatDuration(Duration(milliseconds: (s.start * 1000).round())),
                          style: AppText.caption.copyWith(
                            color: active ? AppColors.blue : AppColors.tertiary,
                            fontFeatures: AppText.tabular,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: AnimatedDefaultTextStyle(
                        duration: AppMotion.fast,
                        style: AppText.body.copyWith(
                          color: active ? AppColors.blue : AppColors.label,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                          height: 1.42,
                        ),
                        child: Text(s.text.trim()),
                      ),
                    ),
                  ]),
                ),
              );
              if (isNew) {
                tile = TweenAnimationBuilder<double>(
                  key: ValueKey('new-$i'),
                  tween: Tween(begin: 0, end: 1),
                  duration: AppMotion.medium,
                  curve: AppMotion.spring,
                  builder: (context, v, child) => Opacity(
                    opacity: v,
                    child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child),
                  ),
                  child: tile,
                );
              }
              return tile;
            },
          ),
        ),
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({
    required this.peaks,
    required this.progress,
    required this.position,
    required this.total,
    required this.playing,
    required this.rate,
    required this.onSeek,
    required this.onToggle,
    required this.onBack,
    required this.onForward,
    required this.onRate,
    required this.onExport,
  });

  final List<double> peaks;
  final double progress;
  final Duration position;
  final Duration total;
  final bool playing;
  final double rate;
  final ValueChanged<double> onSeek;
  final VoidCallback onToggle;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onRate;
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    String rateLabel(double r) => '${r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toString()}×';
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.glass,
            border: Border(top: BorderSide(color: AppColors.separator, width: 0.5)),
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, 10 + bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SeekWaveform(peaks: peaks, progress: progress, onSeek: onSeek, height: 40),
            const SizedBox(height: 6),
            Row(children: [
              Text(formatDuration(position), style: AppText.caption.copyWith(fontFeatures: AppText.tabular)),
              const Spacer(),
              Text('-${formatDuration(total - position < Duration.zero ? Duration.zero : total - position)}',
                  style: AppText.caption.copyWith(fontFeatures: AppText.tabular)),
            ]),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Pressable(
                onTap: onRate,
                scale: 0.9,
                haptics: HapticKind.selection,
                child: Container(
                  width: 52,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(color: AppColors.fill, shape: const StadiumBorder()),
                  child: Text(rateLabel(rate),
                      style: AppText.subhead.copyWith(fontWeight: FontWeight.w700, fontFeatures: AppText.tabular)),
                ),
              ),
              CircleIconButton(
                icon: CupertinoIcons.gobackward_15,
                onTap: onBack,
                size: 46,
                iconSize: 28,
                color: AppColors.label,
                background: const Color(0x00000000),
              ),
              Pressable(
                onTap: onToggle,
                scale: 0.88,
                haptics: HapticKind.medium,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: AppColors.blue,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: AppColors.blue.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: AnimatedSwitcher(
                    duration: AppMotion.fast,
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: Icon(
                      playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                      key: ValueKey(playing),
                      color: AppColors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
              CircleIconButton(
                icon: CupertinoIcons.goforward_15,
                onTap: onForward,
                size: 46,
                iconSize: 28,
                color: AppColors.label,
                background: const Color(0x00000000),
              ),
              CircleIconButton(
                icon: CupertinoIcons.square_arrow_up,
                onTap: onExport,
                size: 40,
                iconSize: 20,
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
