// Host-side check of the transcription core on a real file.
// Run: BENCH_PCM=... BENCH_MODEL=dir/prefix BENCH_VAD=... flutter test test/bench_test.dart
import 'dart:ffi';
import 'dart:io';

import 'package:audioform/services/transcribe_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

void main() {
  final env = Platform.environment;
  test('bench', () {
    final m = env['BENCH_MODEL']!;
    // Preload the bundled onnxruntime so a system copy isn't picked up.
    DynamicLibrary.open('${env['BENCH_LIB']}/onnxruntime.dll');
    so.initBindings(env['BENCH_LIB']);
    final sw = Stopwatch()..start();
    final lines = <String>[];
    runTranscription(
      EngineJob(
        pcmPath: env['BENCH_PCM']!,
        encoder: '$m-encoder.int8.onnx',
        decoder: '$m-decoder.int8.onnx',
        tokens: '$m-tokens.txt',
        vadModel: env['BENCH_VAD']!,
        language: env['BENCH_LANG'] ?? '',
        task: 'transcribe',
        threads: 4,
      ),
      (msg) {
        if (msg['t'] == 's') {
          final s = msg['s'] as double, e = msg['e'] as double;
          lines.add('[${s.toStringAsFixed(1)}-${e.toStringAsFixed(1)}] ${msg['x']}');
        } else if (msg['t'] == 'l') {
          lines.add('lang=${msg['v']}');
        } else if (msg['t'] == 'e') {
          lines.add('ERROR ${msg['v']}');
        }
      },
    );
    // ignore: avoid_print
    print('${lines.join('\n')}\n(${sw.elapsedMilliseconds} ms)');
  }, skip: env['BENCH_PCM'] == null, timeout: const Timeout(Duration(minutes: 20)));
}
