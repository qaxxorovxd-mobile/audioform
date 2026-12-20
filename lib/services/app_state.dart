import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'catalog.dart';
import 'engine.dart';
import 'model_manager.dart';
import 'settings.dart';
import 'store.dart';

enum ExportFormat { txt, srt, vtt }

/// Central app state: recordings + background transcription queue.
class AppState extends ChangeNotifier {
  AppState._(this.settings, this.models, this.store, this._vadPath);

  static Future<AppState> create() async {
    final settings = await Settings.load();
    final models = await ModelManager.create();
    final store = await Store.open();
    final vad = await ensureVadModel();
    final s = AppState._(settings, models, store, vad);
    await s._load();
    return s;
  }

  final Settings settings;
  final ModelManager models;
  final Store store;
  final String _vadPath;

  /// Fires on any change of recordings, settings or model downloads.
  late final Listenable changes = Listenable.merge([this, settings, models]);

  List<Recording> recordings = [];
  Recording? _active;
  EngineRun? _run;
  bool _activeTranslate = false;

  bool isBusy(Recording r) => _active?.id == r.id;

  Future<void> _load() async {
    recordings = await store.all();
    for (final r in recordings) {
      if (r.status == RecStatus.processing) {
        r.status = RecStatus.queued;
        await store.save(r);
      }
    }
    notifyListeners();
    // Fix active model if it vanished.
    if (settings.activeModel != null && !models.isReady(settings.activeModel!)) {
      final d = models.downloaded;
      settings.activeModel = d.isEmpty ? null : d.first.id;
    }
    scheduleMicrotask(_pump);
  }

  WhisperModel? get activeModel {
    final m = modelById(settings.activeModel);
    if (m == null || !models.isReady(m.id)) return null;
    return m;
  }

  Recording? byId(String id) {
    for (final r in recordings) {
      if (r.id == id) return r;
    }
    return null;
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${math.Random().nextInt(1 << 20).toRadixString(36)}';

  /// Path for a fresh microphone recording file.
  Future<(String id, String path)> newRecordingTarget() async {
    final id = _newId();
    return (id, p.join(store.audioDir.path, '$id.wav'));
  }

  Future<Recording> addRecording({
    required String id,
    required String path,
    required String title,
    required RecSource source,
    int durationMs = 0,
    List<double> peaks = const [],
  }) async {
    final r = Recording(
      id: id,
      title: title,
      createdAt: DateTime.now(),
      audioFile: p.basename(path),
      source: source,
      durationMs: durationMs,
      language: settings.speechLanguage,
      peaks: peaks,
      status: settings.autoTranscribe ? RecStatus.queued : RecStatus.idle,
    );
    recordings.insert(0, r);
    await store.save(r);
    notifyListeners();
    _pump();
    return r;
  }

  /// Copies a picked file into the sandbox and queues it.
  Future<Recording> importFile(String srcPath, String name, RecSource source) async {
    final id = _newId();
    var ext = p.extension(name).toLowerCase();
    if (ext.isEmpty) ext = source == RecSource.video ? '.mp4' : '.m4a';
    final dest = p.join(store.audioDir.path, '$id$ext');
    await File(srcPath).copy(dest);
    final title = p.basenameWithoutExtension(name).replaceAll('_', ' ').trim();
    return addRecording(
      id: id,
      path: dest,
      title: title.isEmpty ? name : title,
      source: source,
    );
  }

  Future<void> rename(Recording r, String title) async {
    r.title = title.trim().isEmpty ? r.title : title.trim();
    await store.save(r);
    notifyListeners();
  }

  Future<void> toggleFavorite(Recording r) async {
    r.favorite = !r.favorite;
    await store.save(r);
    notifyListeners();
  }

  Future<void> delete(Recording r) async {
    if (isBusy(r)) _cancelActive();
    recordings.removeWhere((x) => x.id == r.id);
    notifyListeners();
    await store.delete(r);
    _pump();
  }

  Future<void> setDuration(Recording r, int ms) async {
    if (ms <= 0 || r.durationMs == ms) return;
    r.durationMs = ms;
    await store.save(r);
    notifyListeners();
  }

  /// Queue (re)transcription, optionally with a different language.
  Future<void> transcribe(Recording r, {String? language}) async {
    if (isBusy(r)) _cancelActive();
    if (language != null) r.language = language;
    r.status = RecStatus.queued;
    r.error = null;
    r.progress = 0;
    await store.save(r);
    notifyListeners();
    _pump();
  }

  Future<void> cancel(Recording r) async {
    if (isBusy(r)) _cancelActive();
    r.status = r.segments.isEmpty ? RecStatus.idle : RecStatus.done;
    r.translating = false;
    await store.save(r);
    notifyListeners();
    _pump();
  }

  Future<void> translate(Recording r) async {
    if (_active != null) return;
    r.translating = true;
    notifyListeners();
    await _process(r, translate: true);
    _pump();
  }

  void _cancelActive() {
    _run?.cancel();
    _run = null;
    final a = _active;
    if (a != null) {
      a.translating = false;
      a.progress = 0;
    }
    _active = null;
    _releaseWake();
  }

  void _pump() {
    if (_active != null) return;
    if (activeModel == null) return;
    final queue = recordings.where((r) => r.status == RecStatus.queued).toList();
    if (queue.isEmpty) return;
    queue.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    unawaited(_process(queue.first).then((_) => _pump()));
  }

  /// Called after the active model changes or a download finishes.
  void kick() => _pump();

  Future<void> _process(Recording r, {bool translate = false}) async {
    final model = activeModel;
    if (model == null) {
      r.translating = false;
      notifyListeners();
      return;
    }
    _active = r;
    _activeTranslate = translate;
    if (!translate) {
      r.status = RecStatus.processing;
      r.segments = [];
      r.detectedLanguage = '';
      r.modelId = model.id;
    } else {
      r.translation = [];
    }
    r.progress = 0;
    r.error = null;
    notifyListeners();
    if (settings.keepAwake) unawaited(WakelockPlus.enable().catchError((_) {}));

    final tmp = await getTemporaryDirectory();
    final pcm = p.join(tmp.path, '${r.id}.pcm');
    try {
      final samples = await AudioDecoder.decode(store.audioPath(r), pcm);
      if (!identical(_active, r)) return;
      final ms = samples * 1000 ~/ kSampleRate;
      if (r.durationMs == 0 || (r.durationMs - ms).abs() > 1500) r.durationMs = ms;

      final paths = models.pathsFor(model);
      final lang = translate
          ? (r.language.isNotEmpty ? r.language : r.detectedLanguage)
          : r.language;
      final run = await EngineRun.start(EngineJob(
        pcmPath: pcm,
        encoder: paths.encoder,
        decoder: paths.decoder,
        tokens: paths.tokens,
        vadModel: _vadPath,
        language: lang,
        task: translate ? 'translate' : 'transcribe',
        threads: Platform.numberOfProcessors.clamp(2, 4),
      ));
      if (!identical(_active, r)) {
        run.cancel();
        return;
      }
      _run = run;
      final segs = <Segment>[];
      String? failure;
      await for (final ev in run.events) {
        if (!identical(_active, r)) break;
        switch (ev) {
          case EngineProgress(:final value):
            r.progress = value;
          case EngineSegment(:final segment):
            segs.add(segment);
            if (translate) {
              r.translation = List.of(segs);
            } else {
              r.segments = List.of(segs);
            }
          case EngineLanguage(:final code):
            if (!translate) r.detectedLanguage = code;
          case EnginePeaks(:final peaks):
            if (r.peaks.isEmpty || !translate) r.peaks = peaks;
          case EngineDone():
            break;
          case EngineError(:final message):
            failure = message;
        }
        notifyListeners();
      }
      if (!identical(_active, r)) return;
      if (failure != null) throw StateError(failure);
      if (!translate) r.status = RecStatus.done;
    } catch (e) {
      if (identical(_active, r)) {
        if (!translate) r.status = RecStatus.failed;
        r.error = e.toString();
      }
    } finally {
      final f = File(pcm);
      if (await f.exists()) {
        try {
          await f.delete();
        } catch (_) {}
      }
      if (identical(_active, r)) {
        _active = null;
        _run = null;
        _releaseWake();
      }
      r.translating = false;
      r.progress = r.status == RecStatus.done ? 1 : r.progress;
      if (recordings.any((x) => x.id == r.id)) await store.save(r);
      notifyListeners();
    }
  }

  bool get activeIsTranslation => _active != null && _activeTranslate;

  void _releaseWake() {
    if (!models.anyDownloading) unawaited(WakelockPlus.disable().catchError((_) {}));
  }

  // ---------------------------------------------------------------- export

  static String _ts(double sec, String sep) {
    final ms = (sec * 1000).round();
    final h = (ms ~/ 3600000).toString().padLeft(2, '0');
    final m = ((ms ~/ 60000) % 60).toString().padLeft(2, '0');
    final s = ((ms ~/ 1000) % 60).toString().padLeft(2, '0');
    final r = (ms % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s$sep$r';
  }

  static String build(List<Segment> segs, ExportFormat f, {String title = ''}) {
    final b = StringBuffer();
    switch (f) {
      case ExportFormat.txt:
        if (title.isNotEmpty) b.writeln('$title\n');
        for (final s in segs) {
          b.writeln(s.text.trim());
        }
      case ExportFormat.srt:
        for (var i = 0; i < segs.length; i++) {
          b
            ..writeln(i + 1)
            ..writeln('${_ts(segs[i].start, ',')} --> ${_ts(segs[i].end, ',')}')
            ..writeln(segs[i].text.trim())
            ..writeln();
        }
      case ExportFormat.vtt:
        b.writeln('WEBVTT\n');
        for (final s in segs) {
          b
            ..writeln('${_ts(s.start, '.')} --> ${_ts(s.end, '.')}')
            ..writeln(s.text.trim())
            ..writeln();
        }
    }
    return b.toString();
  }

  Future<void> export(Recording r, ExportFormat f, {bool translation = false, Rect? origin}) async {
    final segs = translation ? r.translation : r.segments;
    final tmp = await getTemporaryDirectory();
    final safe = r.title.replaceAll(RegExp(r'[^\w\- \u0400-\u04FF]'), '').trim();
    final name = '${safe.isEmpty ? 'audioform' : safe}${translation ? '.en' : ''}.${f.name}';
    final file = File(p.join(tmp.path, name));
    await file.writeAsString(build(segs, f, title: r.title));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      subject: r.title,
      sharePositionOrigin: origin,
    ));
  }

  Future<void> shareAudio(Recording r, {Rect? origin}) async {
    await SharePlus.instance.share(ShareParams(
      files: [XFile(store.audioPath(r))],
      subject: r.title,
      sharePositionOrigin: origin,
    ));
  }
}
