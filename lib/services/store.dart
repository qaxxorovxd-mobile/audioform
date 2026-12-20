import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

enum RecStatus { idle, queued, processing, done, failed }

enum RecSource { mic, audio, video }

class Segment {
  const Segment(this.start, this.end, this.text);
  final double start;
  final double end;
  final String text;

  Map<String, dynamic> toJson() => {'s': start, 'e': end, 't': text};
  factory Segment.fromJson(Map<String, dynamic> j) =>
      Segment((j['s'] as num).toDouble(), (j['e'] as num).toDouble(), j['t'] as String);
}

class Recording {
  Recording({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.audioFile,
    required this.source,
    this.durationMs = 0,
    this.status = RecStatus.idle,
    this.language = '',
    this.detectedLanguage = '',
    this.modelId = '',
    this.segments = const [],
    this.translation = const [],
    this.peaks = const [],
    this.favorite = false,
    this.error,
  });

  final String id;
  String title;
  final DateTime createdAt;

  /// File name inside the app's audio directory.
  final String audioFile;
  final RecSource source;
  int durationMs;
  RecStatus status;
  String language;
  String detectedLanguage;
  String modelId;
  List<Segment> segments;
  List<Segment> translation;
  List<double> peaks;
  bool favorite;
  String? error;

  /// Transient (not persisted).
  double progress = 0;
  bool translating = false;

  Duration get duration => Duration(milliseconds: durationMs);
  String get text => segments.map((s) => s.text.trim()).where((t) => t.isNotEmpty).join(' ');
  String get translationText =>
      translation.map((s) => s.text.trim()).where((t) => t.isNotEmpty).join(' ');

  Map<String, Object?> toRow() => {
        'id': id,
        'title': title,
        'created_at': createdAt.millisecondsSinceEpoch,
        'audio_file': audioFile,
        'source': source.name,
        'duration_ms': durationMs,
        'status': status.name,
        'language': language,
        'detected_language': detectedLanguage,
        'model_id': modelId,
        'segments': jsonEncode(segments.map((s) => s.toJson()).toList()),
        'translation': jsonEncode(translation.map((s) => s.toJson()).toList()),
        'peaks': jsonEncode(peaks.map((v) => double.parse(v.toStringAsFixed(3))).toList()),
        'favorite': favorite ? 1 : 0,
        'error': error,
      };

  static List<Segment> _segs(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    return (jsonDecode(raw) as List).map((e) => Segment.fromJson(e as Map<String, dynamic>)).toList();
  }

  factory Recording.fromRow(Map<String, Object?> r) => Recording(
        id: r['id'] as String,
        title: r['title'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        audioFile: r['audio_file'] as String,
        source: RecSource.values.byName(r['source'] as String),
        durationMs: r['duration_ms'] as int,
        status: RecStatus.values.byName(r['status'] as String),
        language: r['language'] as String? ?? '',
        detectedLanguage: r['detected_language'] as String? ?? '',
        modelId: r['model_id'] as String? ?? '',
        segments: _segs(r['segments']),
        translation: _segs(r['translation']),
        peaks: (r['peaks'] is String && (r['peaks'] as String).isNotEmpty)
            ? (jsonDecode(r['peaks'] as String) as List).map((e) => (e as num).toDouble()).toList()
            : const [],
        favorite: (r['favorite'] as int? ?? 0) == 1,
        error: r['error'] as String?,
      );
}

class Store {
  Store._(this._db, this.audioDir);

  final Database _db;
  final Directory audioDir;

  static Future<Store> open() async {
    final docs = await getApplicationDocumentsDirectory();
    final audio = Directory(p.join(docs.path, 'audio'));
    await audio.create(recursive: true);
    final db = await openDatabase(
      p.join(docs.path, 'audioform.db'),
      version: 1,
      onCreate: (db, v) => db.execute('''
        CREATE TABLE recordings (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          audio_file TEXT NOT NULL,
          source TEXT NOT NULL,
          duration_ms INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL,
          language TEXT,
          detected_language TEXT,
          model_id TEXT,
          segments TEXT,
          translation TEXT,
          peaks TEXT,
          favorite INTEGER NOT NULL DEFAULT 0,
          error TEXT
        )'''),
    );
    return Store._(db, audio);
  }

  String audioPath(Recording r) => p.join(audioDir.path, r.audioFile);

  Future<List<Recording>> all() async {
    final rows = await _db.query('recordings', orderBy: 'created_at DESC');
    return rows.map(Recording.fromRow).toList();
  }

  Future<void> save(Recording r) =>
      _db.insert('recordings', r.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> delete(Recording r) async {
    await _db.delete('recordings', where: 'id = ?', whereArgs: [r.id]);
    final f = File(audioPath(r));
    if (await f.exists()) await f.delete();
  }
}
