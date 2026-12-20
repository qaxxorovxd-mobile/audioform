/// Whisper models (int8 quantized, sherpa-onnx export) available for download.
class WhisperModel {
  const WhisperModel({
    required this.id,
    required this.name,
    required this.repo,
    required this.prefix,
    required this.encoderBytes,
    required this.decoderBytes,
    required this.speed,
    required this.accuracy,
    required this.minRamGb,
    this.recommended = false,
  });

  final String id;
  final String name;
  final String repo;
  final String prefix;
  final int encoderBytes;
  final int decoderBytes;

  /// 1..5 scales used for the little meters in the UI.
  final int speed;
  final int accuracy;
  final int minRamGb;
  final bool recommended;

  static const tokensBytes = 816730;

  int get totalBytes => encoderBytes + decoderBytes + tokensBytes;

  String get encoderFile => '$prefix-encoder.int8.onnx';
  String get decoderFile => '$prefix-decoder.int8.onnx';
  String get tokensFile => '$prefix-tokens.txt';

  List<(String file, int bytes)> get files => [
        (tokensFile, tokensBytes),
        (encoderFile, encoderBytes),
        (decoderFile, decoderBytes),
      ];

  String urlFor(String file) =>
      'https://huggingface.co/csukuangfj/$repo/resolve/main/$file';
}

const whisperModels = <WhisperModel>[
  WhisperModel(
    id: 'tiny',
    name: 'Whisper Tiny',
    repo: 'sherpa-onnx-whisper-tiny',
    prefix: 'tiny',
    encoderBytes: 12937772,
    decoderBytes: 89855401,
    speed: 5,
    accuracy: 2,
    minRamGb: 2,
  ),
  WhisperModel(
    id: 'base',
    name: 'Whisper Base',
    repo: 'sherpa-onnx-whisper-base',
    prefix: 'base',
    encoderBytes: 29120534,
    decoderBytes: 130672026,
    speed: 4,
    accuracy: 3,
    minRamGb: 3,
    recommended: true,
  ),
  WhisperModel(
    id: 'small',
    name: 'Whisper Small',
    repo: 'sherpa-onnx-whisper-small',
    prefix: 'small',
    encoderBytes: 112442483,
    decoderBytes: 262226114,
    speed: 3,
    accuracy: 4,
    minRamGb: 4,
  ),
  WhisperModel(
    id: 'medium',
    name: 'Whisper Medium',
    repo: 'sherpa-onnx-whisper-medium',
    prefix: 'medium',
    encoderBytes: 374196283,
    decoderBytes: 571059257,
    speed: 1,
    accuracy: 5,
    minRamGb: 6,
  ),
  WhisperModel(
    id: 'turbo',
    name: 'Whisper Large v3 Turbo',
    repo: 'sherpa-onnx-whisper-turbo',
    prefix: 'turbo',
    encoderBytes: 674716297,
    decoderBytes: 361080764,
    speed: 2,
    accuracy: 5,
    minRamGb: 6,
  ),
];

WhisperModel? modelById(String? id) {
  for (final m in whisperModels) {
    if (m.id == id) return m;
  }
  return null;
}

/// Speech languages offered for transcription ('' = automatic detection).
const speechLanguages = <(String code, String native)>[
  ('', ''),
  ('uz', "O'zbekcha"),
  ('en', 'English'),
  ('ru', 'Русский'),
  ('tr', 'Türkçe'),
  ('kk', 'Қазақша'),
  ('tg', 'Тоҷикӣ'),
  ('ar', 'العربية'),
  ('de', 'Deutsch'),
  ('fr', 'Français'),
  ('es', 'Español'),
  ('zh', '中文'),
  ('ko', '한국어'),
  ('ja', '日本語'),
];
