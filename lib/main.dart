import 'dart:ui' show PlatformDispatcher;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalCupertinoLocalizations;

import 'core/l10n.dart';
import 'core/theme.dart';
import 'services/app_state.dart';
import 'ui/home/home_page.dart';
import 'ui/onboarding/onboarding.dart';
import 'ui/widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final state = await AppState.create();
  L.t = L.of(state.settings.uiLanguage ?? PlatformDispatcher.instance.locale.languageCode);
  AppColors.dark = _resolveDark(state.settings.themeMode);
  _applySystemBars();
  runApp(AudioformApp(state: state));
}

bool _resolveDark(String mode) => switch (mode) {
      'dark' => true,
      'light' => false,
      _ => PlatformDispatcher.instance.platformBrightness == Brightness.dark,
    };

void _applySystemBars() {
  final dark = AppColors.dark;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: const Color(0x00000000),
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: const Color(0x00000000),
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  ));
}

class AudioformApp extends StatefulWidget {
  const AudioformApp({super.key, required this.state});
  final AppState state;

  @override
  State<AudioformApp> createState() => _AudioformAppState();
}

class _AudioformAppState extends State<AudioformApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.state.settings.addListener(_onSettings);
    widget.state.models.addListener(_onModels);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _syncTheme();

  /// Switches palette and repaints every widget (including const ones and
  /// pages deeper in the navigator) so light/dark changes apply instantly.
  void _syncTheme() {
    final dark = _resolveDark(widget.state.settings.themeMode);
    if (dark == AppColors.dark) return;
    AppColors.dark = dark;
    _applySystemBars();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      if (mounted) (context as Element).visitChildren(mark);
    });
  }

  void _onSettings() {
    final l = L.of(widget.state.settings.uiLanguage);
    if (l.code != L.t.code) {
      setState(() => L.t = l);
    } else {
      setState(() {});
    }
    _syncTheme();
    widget.state.kick();
  }

  void _onModels() => widget.state.kick();

  @override
  Widget build(BuildContext context) {
    final s = widget.state.settings;
    return AppScope(
      state: widget.state,
      child: CupertinoApp(
        title: 'Audioform',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: Locale(L.t.code),
        supportedLocales: const [Locale('uz'), Locale('en'), Locale('ru')],
        localizationsDelegates: const [
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          DefaultCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: child!,
        ),
        home: s.onboarded ? const HomePage() : const OnboardingFlow(),
      ),
    );
  }
}
