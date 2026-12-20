import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'catalog.dart';

enum ModelState { none, downloading, paused, ready, failed }

class ModelStatus {
  const ModelStatus(this.state, {this.received = 0, this.total = 0, this.speed = 0, this.error});
  final ModelState state;
  final int received;
  final int total;

  /// Bytes per second (smoothed).
  final double speed;
  final String? error;

  double get progress => total == 0 ? 0 : (received / total).clamp(0, 1);
}

class ModelPaths {
  const ModelPaths(this.encoder, this.decoder, this.tokens);
  final String encoder;
  final String decoder;
  final String tokens;
}

/// Downloads Whisper models once, keeps them on device, works offline after.
class ModelManager extends ChangeNotifier {
  ModelManager._(this._root);

  static Future<ModelManager> create() async {
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(support.path, 'models'));
    await root.create(recursive: true);
    final m = ModelManager._(root);
    await m._scan();
    return m;
  }

  final Directory _root;
  final Map<String, ModelStatus> _status = {};
  final Map<String, _Job> _jobs = {};

  ModelStatus status(String id) => _status[id] ?? const ModelStatus(ModelState.none);
  bool isReady(String id) => status(id).state == ModelState.ready;
  bool get anyDownloading => _jobs.isNotEmpty;

  List<WhisperModel> get downloaded =>
      whisperModels.where((m) => isReady(m.id)).toList();

  Directory dirFor(String id) => Directory(p.join(_root.path, id));

  ModelPaths pathsFor(WhisperModel m) {
    final d = dirFor(m.id).path;
    return ModelPaths(
      p.join(d, m.encoderFile),
      p.join(d, m.decoderFile),
      p.join(d, m.tokensFile),
    );
  }

  Future<void> _scan() async {
    for (final m in whisperModels) {
      _status[m.id] = await _inspect(m);
    }
    notifyListeners();
  }

  /// Large files are fetched over several parallel HTTP range requests.
  static const _parallel = 4;

  static List<(int, int)> _ranges(int bytes) {
    final n = bytes < 16 * 1024 * 1024 ? 1 : _parallel;
    final size = (bytes / n).ceil();
    return [for (var i = 0; i < n; i++) (i * size, math.min(bytes, (i + 1) * size) - 1)];
  }

  static File _seg(File target, int i) => File('${target.path}.p$i');

  Future<ModelStatus> _inspect(WhisperModel m) async {
    var have = 0;
    var complete = true;
    for (final (file, bytes) in m.files) {
      final f = File(p.join(dirFor(m.id).path, file));
      if (await f.exists() && await f.length() == bytes) {
        have += bytes;
        continue;
      }
      complete = false;
      final ranges = _ranges(bytes);
      for (var i = 0; i < ranges.length; i++) {
        final seg = _seg(f, i);
        if (await seg.exists()) {
          have += math.min(await seg.length(), ranges[i].$2 - ranges[i].$1 + 1);
        }
      }
    }
    if (complete) return ModelStatus(ModelState.ready, received: m.totalBytes, total: m.totalBytes);
    if (have > 0) return ModelStatus(ModelState.paused, received: have, total: m.totalBytes);
    return const ModelStatus(ModelState.none);
  }

  Future<int> usedBytes() async {
    var sum = 0;
    if (!await _root.exists()) return 0;
    await for (final e in _root.list(recursive: true)) {
      if (e is File) sum += await e.length();
    }
    return sum;
  }

  /// Starts (or resumes) a download. Completes when finished, paused or failed.
  Future<void> download(WhisperModel m) async {
    if (_jobs.containsKey(m.id) || isReady(m.id)) return;
    final job = _Job();
    _jobs[m.id] = job;
    unawaited(WakelockPlus.enable().catchError((_) {}));
    final dir = dirFor(m.id);
    await dir.create(recursive: true);

    job.received = (await _inspect(m)).received;
    _set(m.id, ModelStatus(ModelState.downloading, received: job.received, total: m.totalBytes));

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..idleTimeout = const Duration(seconds: 30)
      ..maxConnectionsPerHost = _parallel + 2;
    job.client = client;

    // Live progress + smoothed speed, independent of how many workers run.
    var lastBytes = job.received;
    var lastTick = DateTime.now();
    var speed = 0.0;
    final ticker = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (job.cancelled) return;
      final now = DateTime.now();
      final dt = now.difference(lastTick).inMilliseconds;
      if (dt <= 0) return;
      final inst = (job.received - lastBytes) * 1000 / dt;
      speed = speed == 0 ? inst : speed * 0.75 + inst * 0.25;
      lastBytes = job.received;
      lastTick = now;
      _set(m.id, ModelStatus(ModelState.downloading,
          received: math.min(job.received, m.totalBytes), total: m.totalBytes, speed: speed));
    });

    try {
      for (final (file, bytes) in m.files) {
        final target = File(p.join(dir.path, file));
        if (await target.exists() && await target.length() == bytes) continue;
        final legacy = File('${target.path}.part');
        if (await legacy.exists()) await legacy.delete();

        final ranges = _ranges(bytes);
        final url = Uri.parse(m.urlFor(file));
        await Future.wait([
          for (var i = 0; i < ranges.length; i++)
            _fetchRange(url, _seg(target, i), ranges[i].$1, ranges[i].$2, job, client),
        ]);
        if (job.cancelled) break;

        for (var i = 0; i < ranges.length; i++) {
          final len = ranges[i].$2 - ranges[i].$1 + 1;
          if (await _seg(target, i).length() != len) throw const HttpException('size mismatch');
        }
        if (ranges.length == 1) {
          await _seg(target, 0).rename(target.path);
        } else {
          final tmp = File('${target.path}.join');
          final sink = tmp.openWrite();
          for (var i = 0; i < ranges.length; i++) {
            await sink.addStream(_seg(target, i).openRead());
          }
          await sink.flush();
          await sink.close();
          if (await tmp.length() != bytes) {
            await tmp.delete();
            throw const HttpException('size mismatch');
          }
          await tmp.rename(target.path);
          for (var i = 0; i < ranges.length; i++) {
            await _seg(target, i).delete();
          }
        }
      }
      if (job.cancelled) {
        _set(m.id, await _inspect(m));
      } else {
        _set(m.id, ModelStatus(ModelState.ready, received: m.totalBytes, total: m.totalBytes));
      }
    } catch (e) {
      final s = await _inspect(m);
      _set(
        m.id,
        job.cancelled
            ? s
            : ModelStatus(ModelState.failed, received: s.received, total: m.totalBytes, error: e.toString()),
      );
    } finally {
      ticker.cancel();
      client.close(force: true);
      _jobs.remove(m.id);
      if (_jobs.isEmpty) unawaited(WakelockPlus.disable().catchError((_) {}));
    }
  }

  /// Downloads bytes [start..end] of [url] into [seg], resuming what is there.
  Future<void> _fetchRange(Uri url, File seg, int start, int end, _Job job, HttpClient client) async {
    final len = end - start + 1;
    var attempt = 0;
    while (!job.cancelled) {
      var have = await seg.exists() ? await seg.length() : 0;
      if (have > len) {
        await seg.delete();
        job.received -= have;
        have = 0;
      }
      if (have == len) return;
      try {
        final req = await client.getUrl(url);
        req.followRedirects = true;
        req.maxRedirects = 8;
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=${start + have}-$end');
        final res = await req.close();
        var mode = FileMode.append;
        if (res.statusCode == 200) {
          // Range ignored: only acceptable for a single whole-file segment.
          if (start != 0) throw const HttpException('range not supported');
          job.received -= have;
          have = 0;
          mode = FileMode.write;
        } else if (res.statusCode != 206) {
          throw HttpException('HTTP ${res.statusCode}');
        }
        final sink = seg.openWrite(mode: mode);
        try {
          await for (final chunk in res) {
            if (job.cancelled) break;
            final room = len - have;
            if (room <= 0) break;
            final part = chunk.length > room ? chunk.sublist(0, room) : chunk;
            sink.add(part);
            have += part.length;
            job.received += part.length;
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
        if (job.cancelled || have >= len) return;
        throw const HttpException('connection closed early');
      } catch (e) {
        if (job.cancelled) return;
        attempt++;
        if (attempt > 6) rethrow;
        await Future.delayed(Duration(milliseconds: 800 * attempt));
      }
    }
  }

  void pause(String id) {
    final job = _jobs[id];
    if (job == null) return;
    job.cancelled = true;
    job.client?.close(force: true);
  }

  Future<void> delete(String id) async {
    pause(id);
    while (_jobs.containsKey(id)) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    final d = dirFor(id);
    if (await d.exists()) await d.delete(recursive: true);
    _set(id, const ModelStatus(ModelState.none));
  }

  void _set(String id, ModelStatus s) {
    _status[id] = s;
    notifyListeners();
  }
}

class _Job {
  bool cancelled = false;
  int received = 0;
  HttpClient? client;
}
