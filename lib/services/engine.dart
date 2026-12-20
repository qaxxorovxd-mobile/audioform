import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

import 'store.dart';
import 'transcribe_core.dart';

export 'transcribe_core.dart' show EngineJob, kSampleRate;


/// Converts any audio/video file into raw 16 kHz mono float32 PCM.
class AudioDecoder {
  static const _channel = MethodChannel('audioform/decoder');

  static Future<int> decode(String input, String outPcm) async {
    final ext = p.extension(input).toLowerCase();
    if (ext == '.wav') {
      try {
        return await Isolate.run(() => _wavToPcm(input, outPcm));
      } catch (_) {
        // Fall through to native decoder for exotic WAV encodings.
      }
    }
    final n = await _channel.invokeMethod<int>('decode', {'input': input, 'output': outPcm});
    if (n == null || n <= 0) throw StateError('decode-empty');
    return n;
  }
}

/// Minimal WAV reader (PCM 8/16/24/32-bit & float32) with linear resampling.
int _wavToPcm(String input, String outPcm) {
  final bytes = File(input).readAsBytesSync();
  final bd = ByteData.sublistView(bytes);
  if (bytes.length < 44 || String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') {
    throw const FormatException('not wav');
  }
  var pos = 12;
  int fmt = 1, channels = 1, rate = 16000, bits = 16;
  int dataStart = -1, dataLen = 0;
  while (pos + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(pos, pos + 4));
    var size = bd.getUint32(pos + 4, Endian.little);
    final body = pos + 8;
    if (id == 'fmt ') {
      fmt = bd.getUint16(body, Endian.little);
      channels = bd.getUint16(body + 2, Endian.little);
      rate = bd.getUint32(body + 4, Endian.little);
      bits = bd.getUint16(body + 14, Endian.little);
      if (fmt == 0xFFFE && size >= 26) fmt = bd.getUint16(body + 24, Endian.little);
    } else if (id == 'data') {
      dataStart = body;
      if (size == 0 || body + size > bytes.length) size = bytes.length - body;
      dataLen = size;
      break;
    }
    pos = body + size + (size & 1);
  }
  if (dataStart < 0) throw const FormatException('no data');
  if (!(fmt == 1 || fmt == 3)) throw const FormatException('codec');
  final bps = bits ~/ 8;
  final frames = dataLen ~/ (bps * channels);
  final mono = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    var acc = 0.0;
    for (var c = 0; c < channels; c++) {
      final o = dataStart + (i * channels + c) * bps;
      double v;
      if (fmt == 3 && bits == 32) {
        v = bd.getFloat32(o, Endian.little);
      } else if (bits == 16) {
        v = bd.getInt16(o, Endian.little) / 32768.0;
      } else if (bits == 8) {
        v = (bd.getUint8(o) - 128) / 128.0;
      } else if (bits == 24) {
        var x = bd.getUint8(o) | (bd.getUint8(o + 1) << 8) | (bd.getUint8(o + 2) << 16);
        if (x & 0x800000 != 0) x -= 0x1000000;
        v = x / 8388608.0;
      } else if (bits == 32) {
        v = bd.getInt32(o, Endian.little) / 2147483648.0;
      } else {
        throw const FormatException('bits');
      }
      acc += v;
    }
    mono[i] = acc / channels;
  }
  final out = rate == kSampleRate ? mono : _resample(mono, rate, kSampleRate);
  File(outPcm).writeAsBytesSync(out.buffer.asUint8List(out.offsetInBytes, out.lengthInBytes));
  return out.length;
}

Float32List _resample(Float32List x, int from, int to) {
  // Simple anti-aliasing (moving average) when downsampling, then linear interpolation.
  Float32List src = x;
  if (from > to) {
    final k = (from / to).ceil();
    if (k > 1) {
      final y = Float32List(x.length);
      var sum = 0.0;
      for (var i = 0; i < x.length; i++) {
        sum += x[i];
        if (i >= k) sum -= x[i - k];
        y[i] = sum / math.min(i + 1, k);
      }
      src = y;
    }
  }
  final n = (src.length * to / from).floor();
  final out = Float32List(n);
  final ratio = from / to;
  for (var i = 0; i < n; i++) {
    final t = i * ratio;
    final j = t.floor();
    final f = t - j;
    final a = src[math.min(j, src.length - 1)];
    final b = src[math.min(j + 1, src.length - 1)];
    out[i] = a + (b - a) * f;
  }
  return out;
}

// ---------------------------------------------------------------------------

sealed class EngineEvent {}

class EngineProgress extends EngineEvent {
  EngineProgress(this.value);
  final double value;
}

class EngineSegment extends EngineEvent {
  EngineSegment(this.segment);
  final Segment segment;
}

class EngineLanguage extends EngineEvent {
  EngineLanguage(this.code);
  final String code;
}

class EnginePeaks extends EngineEvent {
  EnginePeaks(this.peaks);
  final List<double> peaks;
}

class EngineDone extends EngineEvent {}

class EngineError extends EngineEvent {
  EngineError(this.message);
  final String message;
}

/// A running transcription inside a background isolate.
class EngineRun {
  EngineRun._(this.events, this._isolate, this._port);

  final Stream<EngineEvent> events;
  final Isolate _isolate;
  final ReceivePort _port;

  static Future<EngineRun> start(EngineJob job) async {
    final port = ReceivePort();
    final controller = StreamController<EngineEvent>();
    final iso = await Isolate.spawn(_entry, (port.sendPort, job),
        onExit: port.sendPort, onError: port.sendPort, errorsAreFatal: true);
    port.listen((msg) {
      if (msg == null) {
        if (!controller.isClosed) {
          controller.add(EngineError('stopped'));
          controller.close();
        }
        port.close();
        return;
      }
      if (msg is List && msg.length == 2 && msg[0] is String && msg[1] is String?) {
        // Uncaught isolate error: [error, stack]
        controller.add(EngineError(msg[0] as String));
        return;
      }
      final m = msg as Map;
      switch (m['t']) {
        case 'p':
          controller.add(EngineProgress((m['v'] as num).toDouble()));
        case 's':
          controller.add(EngineSegment(Segment(m['s'] as double, m['e'] as double, m['x'] as String)));
        case 'l':
          controller.add(EngineLanguage(m['v'] as String));
        case 'k':
          controller.add(EnginePeaks((m['v'] as List).cast<double>()));
        case 'd':
          controller.add(EngineDone());
          controller.close();
        case 'e':
          controller.add(EngineError(m['v'] as String));
          controller.close();
      }
    });
    return EngineRun._(controller.stream, iso, port);
  }

  void cancel() {
    _isolate.kill(priority: Isolate.immediate);
    _port.close();
  }
}

Future<void> _entry((SendPort, EngineJob) args) async {
  final (out, job) = args;
  try {
    so.initBindings();
  } catch (e) {
    out.send({'t': 'e', 'v': e.toString()});
    return;
  }
  runTranscription(job, out.send);
}

/// Copies bundled VAD model to disk once (sherpa-onnx needs a real path).
Future<String> ensureVadModel() async {
  final dir = await getApplicationSupportDirectory();
  final f = File(p.join(dir.path, 'silero_vad.onnx'));
  if (!await f.exists() || await f.length() < 1000) {
    final data = await rootBundle.load('assets/models/silero_vad.onnx');
    await f.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
  }
  return f.path;
}
