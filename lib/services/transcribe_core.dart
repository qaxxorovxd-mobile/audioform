// Pure-Dart transcription core (no Flutter imports) so it can run inside a
// background isolate on device and also in host-side tests.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

const kSampleRate = 16000;

class EngineJob {
  EngineJob({
    required this.pcmPath,
    required this.encoder,
    required this.decoder,
    required this.tokens,
    required this.vadModel,
    required this.language,
    required this.task,
    required this.threads,
  });

  final String pcmPath;
  final String encoder;
  final String decoder;
  final String tokens;
  final String vadModel;
  final String language;
  final String task;
  final int threads;
}

/// A span of audio (in samples) that will be sent to Whisper in one go.
class Chunk {
  Chunk(this.start, this.end);
  int start;
  int end;
  int get length => end - start;
}

String normLang(String raw) =>
    raw.replaceAll('<|', '').replaceAll('|>', '').trim().toLowerCase();

final _hallucinations = RegExp(
  r'^(продолжение следует\.*|субтитры.*|редактор субтитров.*|thank you for watching!?|thanks for watching!?|'
  r'subtitles by.*|amara\.org.*|\[музыка\]|\[music\]|\(music\)|music|♪+|\.+|-+|you)$',
  caseSensitive: false,
);

/// Collapses Whisper "loops" such as "la la la la la la" or a phrase
/// repeated over and over into at most two repetitions.
String cleanText(String text, {int keep = 2}) {
  var t = text.replaceAll(RegExp(r'[♪♫🎵🎶]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  // Repeated phrases of 1..6 words, 3+ times in a row.
  for (var n = 6; n >= 1; n--) {
    final w = r"[^\s]+";
    final phrase = List.filled(n, w).join(r'\s+');
    final re = RegExp('(($phrase)[,.!?]?)(?:\\s+\\2[,.!?]?){$keep,}', caseSensitive: false);
    t = t.replaceAllMapped(re, (m) => List.filled(keep, m[1]).join(' '));
  }
  // Same character 6+ times ("aaaaaa", "!!!!!!").
  t = t.replaceAllMapped(RegExp(r'(.)\1{5,}'), (m) => m[1]! * 3);
  return t.trim();
}

/// True when Whisper ran into its token cap while repeating itself — the
/// classic hallucination on instrumental parts ("Let's go! Let's go! Let's").
bool _looksLikeLoop(String text, int tokens, double seconds) {
  final words = text.toLowerCase().split(RegExp(r'[\s,.!?]+')).where((w) => w.isNotEmpty).toList();
  if (words.length < 3) return false;
  final unique = words.toSet().length / words.length;
  final hitCap = tokens >= (seconds * 6).floor() - 1;
  return (hitCap && unique <= 0.5) || unique <= 0.25;
}

/// Splits a chunk's text into sentences and spreads the chunk's time range
/// over them by length, so every sentence gets its own timestamp.
List<(double, double, String)> splitSentences(String text, double start, double end) {
  final parts = text
      .split(RegExp(r'(?<=[.!?…。？！])\s+'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.length <= 1 || end - start < 5) return [(start, end, text)];
  // Merge very short fragments into their neighbour.
  final merged = <String>[];
  for (final p in parts) {
    if (merged.isNotEmpty && (p.length < 12 || merged.last.length < 12)) {
      merged[merged.length - 1] = '${merged.last} $p';
    } else {
      merged.add(p);
    }
  }
  final totalChars = merged.fold<int>(0, (a, b) => a + b.length);
  final out = <(double, double, String)>[];
  var t = start;
  for (var i = 0; i < merged.length; i++) {
    final dur = (end - start) * merged[i].length / totalChars;
    final e = i == merged.length - 1 ? end : t + dur;
    out.add((t, e, merged[i]));
    t = e;
  }
  return out;
}

/// Groups VAD speech spans into Whisper-sized chunks: padded, with short
/// gaps bridged, so the model gets full phrases (crucial for singing and
/// fast speech) while timestamps stay at sentence granularity.
List<Chunk> buildChunks(List<Chunk> spans, int total,
    {double padBefore = 0.3, double padAfter = 0.45, double maxGap = 1.6, double maxLen = 18}) {
  final pb = (padBefore * kSampleRate).round();
  final pa = (padAfter * kSampleRate).round();
  final gap = (maxGap * kSampleRate).round();
  final maxL = (maxLen * kSampleRate).round();
  final hard = 28 * kSampleRate;
  final out = <Chunk>[];
  for (final s in spans) {
    final a = math.max(0, s.start - pb);
    final b = math.min(total, s.end + pa);
    if (out.isNotEmpty) {
      final last = out.last;
      final merged = b - last.start;
      if (a - last.end <= gap && merged <= maxL) {
        last.end = math.max(last.end, b);
        continue;
      }
      if (a < last.end) {
        // Overlapping padding: split the difference.
        final mid = (last.end + a) ~/ 2;
        last.end = mid;
        out.add(Chunk(mid, b));
        continue;
      }
    }
    out.add(Chunk(a, b));
  }
  // Safety: nothing longer than Whisper's 30 s window.
  final res = <Chunk>[];
  for (final c in out) {
    var s = c.start;
    while (c.end - s > hard) {
      res.add(Chunk(s, s + maxL));
      s += maxL;
    }
    res.add(Chunk(s, c.end));
  }
  return res;
}

/// Runs the whole pipeline. [send] receives the same small maps the UI
/// isolate understands: p (progress), s (segment), l (language),
/// k (peaks), d (done).
void runTranscription(EngineJob job, void Function(Map<String, Object?>) send) {
  so.OfflineRecognizer? rec;
  so.VoiceActivityDetector? vad;
  RandomAccessFile? raf;
  try {
    final total = File(job.pcmPath).lengthSync() ~/ 4;
    if (total == 0) throw StateError('empty');
    raf = File(job.pcmPath).openSync();

    Float32List readSpan(int start, int end) {
      raf!.setPositionSync(start * 4);
      final bytes = raf.readSync((end - start) * 4);
      return Float32List.view(Uint8List.fromList(bytes).buffer, 0, bytes.length ~/ 4);
    }

    // ---- Pass 1: VAD + waveform peaks (fast) -----------------------------
    const buckets = 140;
    final peaks = List<double>.filled(buckets, 0);
    final spans = <Chunk>[];
    try {
      vad = so.VoiceActivityDetector(
        config: so.VadModelConfig(
          sileroVad: so.SileroVadModelConfig(
            model: job.vadModel,
            threshold: 0.38,
            minSilenceDuration: 0.5,
            minSpeechDuration: 0.2,
            maxSpeechDuration: 18,
            windowSize: 512,
          ),
          sampleRate: kSampleRate,
          numThreads: 1,
          debug: false,
        ),
        bufferSizeInSeconds: 60,
      );
    } catch (_) {
      vad = null;
    }

    void drain() {
      while (!vad!.isEmpty()) {
        final seg = vad.front();
        vad.pop();
        spans.add(Chunk(seg.start, seg.start + seg.samples.length));
      }
    }

    var read = 0;
    const block = kSampleRate * 8;
    while (read < total) {
      final n = math.min(block, total - read);
      final f = readSpan(read, read + n);
      for (var i = 0; i < f.length; i++) {
        final b = ((read + i) * buckets ~/ total).clamp(0, buckets - 1);
        final v = f[i].abs();
        if (v > peaks[b]) peaks[b] = v;
      }
      if (vad != null) {
        for (var o = 0; o + 512 <= f.length; o += 512) {
          vad.acceptWaveform(Float32List.sublistView(f, o, o + 512));
        }
        final rem = f.length % 512;
        if (rem != 0) {
          vad.acceptWaveform(Float32List(512)..setAll(0, Float32List.sublistView(f, f.length - rem)));
        }
        drain();
      }
      read += n;
      send({'t': 'p', 'v': 0.08 * read / total});
    }
    if (vad != null) {
      vad.flush();
      drain();
    }
    final maxPeak = peaks.fold<double>(0.0001, math.max);
    send({'t': 'k', 'v': [for (final v in peaks) math.sqrt(v / maxPeak)]});

    final chunks = vad == null
        ? [for (var s = 0; s < total; s += 18 * kSampleRate) Chunk(s, math.min(total, s + 18 * kSampleRate))]
        : buildChunks(spans, total);

    // ---- Pass 2: Whisper over chunks --------------------------------------
    var lang = job.language;
    so.OfflineRecognizerConfig cfg(String language) => so.OfflineRecognizerConfig(
          model: so.OfflineModelConfig(
            whisper: so.OfflineWhisperModelConfig(
              encoder: job.encoder,
              decoder: job.decoder,
              language: language,
              task: job.task,
            ),
            tokens: job.tokens,
            numThreads: job.threads,
            debug: false,
            modelType: 'whisper',
          ),
        );
    rec = so.OfflineRecognizer(cfg(lang));

    final votes = <String, int>{};
    final work = chunks.fold<int>(0, (a, c) => a + c.length);
    var done = 0;
    var emitted = 0;
    String? lastText;

    for (final c in chunks) {
      if (c.length < kSampleRate * 0.3) {
        done += c.length;
        continue;
      }
      final samples = readSpan(c.start, c.end);
      final stream = rec.createStream();
      stream.acceptWaveform(samples: samples, sampleRate: kSampleRate);
      rec.decode(stream);
      final r = rec.getResult(stream);
      stream.free();

      if (job.language.isEmpty && lang.isEmpty && r.lang.isNotEmpty && c.length >= kSampleRate * 2) {
        final code = normLang(r.lang);
        if (code.isNotEmpty) {
          votes[code] = (votes[code] ?? 0) + c.length ~/ kSampleRate;
          final best = votes.entries.reduce((a, b) => a.value >= b.value ? a : b);
          send({'t': 'l', 'v': best.key});
          final secs = votes.values.fold<int>(0, (a, b) => a + b);
          // Lock once ~25 s of speech agree, so later short lines are stable.
          if (secs >= 25 && best.value * 2 > secs) {
            lang = best.key;
            try {
              rec.setConfig(cfg(lang));
            } catch (_) {}
          }
        }
      }

      var text = cleanText(r.text);
      done += c.length;
      if (_looksLikeLoop(text, r.tokens.length, c.length / kSampleRate)) {
        // Short instrumental bits that loop are pure hallucination; in longer
        // chunks keep the content but only one copy of the repeated phrase.
        text = c.length < kSampleRate * 6 ? '' : cleanText(r.text, keep: 1);
      }
      send({'t': 'p', 'v': 0.08 + 0.91 * done / work});
      if (text.isEmpty || _hallucinations.hasMatch(text)) continue;
      if (lastText != null && text.toLowerCase() == lastText.toLowerCase() && c.length < kSampleRate * 3) {
        continue;
      }
      lastText = text;
      for (final (st, en, sentence) in splitSentences(text, c.start / kSampleRate, c.end / kSampleRate)) {
        emitted++;
        send({'t': 's', 's': st, 'e': en, 'x': sentence});
      }
    }

    send({'t': 'p', 'v': 1.0});
    send({'t': 'd', 'n': emitted});
  } catch (e) {
    send({'t': 'e', 'v': e.toString()});
  } finally {
    raf?.closeSync();
    vad?.free();
    rec?.free();
  }
}
