import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Settings extends ChangeNotifier {
  Settings._(this._p);

  static Future<Settings> load() async =>
      Settings._(await SharedPreferences.getInstance());

  final SharedPreferences _p;

  /// UI language: 'uz' | 'en' | 'ru' (null until chosen on first launch).
  String? get uiLanguage => _p.getString('ui_lang');
  set uiLanguage(String? v) {
    v == null ? _p.remove('ui_lang') : _p.setString('ui_lang', v);
    notifyListeners();
  }

  /// 'system' | 'light' | 'dark'
  String get themeMode => _p.getString('theme_mode') ?? 'system';
  set themeMode(String v) {
    _p.setString('theme_mode', v);
    notifyListeners();
  }

  bool get onboarded => _p.getBool('onboarded') ?? false;
  set onboarded(bool v) {
    _p.setBool('onboarded', v);
    notifyListeners();
  }

  String? get activeModel => _p.getString('active_model');
  set activeModel(String? v) {
    v == null ? _p.remove('active_model') : _p.setString('active_model', v);
    notifyListeners();
  }

  /// Default speech language for new transcriptions ('' = auto).
  String get speechLanguage => _p.getString('speech_lang') ?? '';
  set speechLanguage(String v) {
    _p.setString('speech_lang', v);
    notifyListeners();
  }

  bool get autoTranscribe => _p.getBool('auto_transcribe') ?? true;
  set autoTranscribe(bool v) {
    _p.setBool('auto_transcribe', v);
    notifyListeners();
  }

  bool get keepAwake => _p.getBool('keep_awake') ?? true;
  set keepAwake(bool v) {
    _p.setBool('keep_awake', v);
    notifyListeners();
  }

  bool get haptics => _p.getBool('haptics') ?? true;
  set haptics(bool v) {
    _p.setBool('haptics', v);
    notifyListeners();
  }

  int get recordingCounter => _p.getInt('rec_counter') ?? 0;
  int nextRecordingNumber() {
    final n = recordingCounter + 1;
    _p.setInt('rec_counter', n);
    return n;
  }
}
