import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../services/catalog.dart';
import '../home/home_page.dart';
import '../settings/model_card.dart';
import '../widgets/common.dart';

/// First launch: language → what it is → pick & download a model.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  int _step = 0;
  bool _forward = true;

  void _go(int step) => setState(() {
        _forward = step > _step;
        _step = step;
      });

  void _finish() {
    final app = AppScope.read(context);
    app.settings.onboarded = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: AppMotion.slow,
      pageBuilder: (_, _, _) => const HomePage(),
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: AppMotion.spring);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: 1.04, end: 1.0).animate(c), child: child),
        );
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final pages = [
      _LanguageStep(onNext: () => _go(1)),
      _IntroStep(onNext: () => _go(2), onBack: () => _go(0)),
      _ModelStep(onDone: _finish, onBack: () => _go(1)),
    ];
    return CupertinoPageScaffold(
      backgroundColor: AppColors.cream,
      child: AnimatedSwitcher(
        duration: AppMotion.slow,
        switchInCurve: AppMotion.spring,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, anim) {
          final incoming = child.key == ValueKey(_step);
          final dir = (_forward == incoming) ? 1.0 : -1.0;
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween(begin: Offset(0.18 * dir, 0), end: Offset.zero).animate(anim),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(key: ValueKey(_step), child: pages[_step]),
      ),
    );
  }
}

// ---------------------------------------------------------------- language

class _LanguageStep extends StatelessWidget {
  const _LanguageStep({required this.onNext});
  final VoidCallback onNext;

  static const _langs = [
    ('uz', "O'zbekcha", 'Uzbek'),
    ('en', 'English', 'English'),
    ('ru', 'Русский', 'Russian'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final current = app.settings.uiLanguage ?? L.t.code;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(flex: 3),
            const Center(child: _Entrance(child: BrandMark(size: 112, animate: true))),
            const SizedBox(height: 28),
            _Entrance(
              delay: 80,
              child: Column(children: [
                Text(L.t.welcome, textAlign: TextAlign.center, style: AppText.largeTitle),
                const SizedBox(height: 4),
                Text('Audioform', textAlign: TextAlign.center,
                    style: AppText.title3.copyWith(color: AppColors.secondary, fontWeight: FontWeight.w500)),
              ]),
            ),
            const Spacer(flex: 2),
            _Entrance(
              delay: 160,
              child: Text(L.t.chooseLanguage, textAlign: TextAlign.center, style: AppText.headline),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _langs.length; i++)
              _Entrance(
                delay: 220 + i * 60,
                child: _LangOption(
                  title: _langs[i].$2,
                  subtitle: _langs[i].$3,
                  selected: current == _langs[i].$1,
                  onTap: () => app.settings.uiLanguage = _langs[i].$1,
                ),
              ),
            const SizedBox(height: 6),
            Text(L.t.chooseLanguageSub, textAlign: TextAlign.center, style: AppText.footnote),
            const Spacer(flex: 2),
            _Entrance(
              delay: 420,
              child: AppButton(
                label: L.t.continueLabel,
                onTap: () {
                  app.settings.uiLanguage ??= current;
                  onNext();
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _LangOption extends StatelessWidget {
  const _LangOption({required this.title, required this.subtitle, required this.selected, required this.onTap});
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      haptics: HapticKind.selection,
      child: AnimatedContainer(
        duration: AppMotion.medium,
        curve: AppMotion.spring,
        margin: const EdgeInsets.only(bottom: 10),
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: ShapeDecoration(
          color: selected ? AppColors.blueSoft : AppColors.card,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: selected ? AppColors.blue : AppColors.hairline, width: selected ? 1.6 : 1),
          ),
          shadows: selected ? null : cardShadow,
        ),
        child: Row(children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.headline),
                if (subtitle != title) Text(subtitle, style: AppText.footnote),
              ],
            ),
          ),
          AnimatedContainer(
            duration: AppMotion.fast,
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? AppColors.blue : const Color(0x00000000),
              border: Border.all(color: selected ? AppColors.blue : AppColors.tertiary, width: 1.6),
            ),
            child: AnimatedScale(
              scale: selected ? 1 : 0,
              duration: AppMotion.medium,
              curve: AppMotion.snappy,
              child: const Icon(CupertinoIcons.checkmark_alt, size: 16, color: CupertinoColors.white),
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- intro

class _IntroStep extends StatefulWidget {
  const _IntroStep({required this.onNext, required this.onBack});
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  State<_IntroStep> createState() => _IntroStepState();
}

class _IntroStepState extends State<_IntroStep> {
  final _pc = PageController();
  double _page = 0;

  @override
  void initState() {
    super.initState();
    _pc.addListener(() => setState(() => _page = _pc.page ?? 0));
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final t = L.t;
    final pages = [
      (const _OfflineArt(), t.intro1Title, t.intro1Body),
      (const _PrivacyArt(), t.intro2Title, t.intro2Body),
      (const _LanguagesArt(), t.intro3Title, t.intro3Body),
    ];
    final last = _page.round() == pages.length - 1;
    return SafeArea(
      child: Column(children: [
        SizedBox(
          height: 48,
          child: Row(children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onPressed: widget.onBack,
              child: const Icon(CupertinoIcons.chevron_back, size: 26),
            ),
            const Spacer(),
            AnimatedOpacity(
              opacity: last ? 0 : 1,
              duration: AppMotion.fast,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                onPressed: last ? null : widget.onNext,
                child: Text(t.skip, style: AppText.body.copyWith(color: AppColors.blue)),
              ),
            ),
          ]),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pc,
            itemCount: pages.length,
            itemBuilder: (context, i) {
              final delta = (_page - i).clamp(-1.0, 1.0);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(children: [
                  const Spacer(),
                  Transform.translate(
                    offset: Offset(delta * 60, 0),
                    child: Opacity(
                      opacity: (1 - delta.abs()).clamp(0, 1),
                      child: SizedBox(height: 280, child: Center(child: pages[i].$1)),
                    ),
                  ),
                  const SizedBox(height: 34),
                  Text(pages[i].$2, textAlign: TextAlign.center, style: AppText.title1),
                  const SizedBox(height: 12),
                  Text(pages[i].$3,
                      textAlign: TextAlign.center,
                      style: AppText.callout.copyWith(color: AppColors.secondary, height: 1.45)),
                  const Spacer(),
                ]),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < pages.length; i++)
              AnimatedContainer(
                duration: AppMotion.medium,
                curve: AppMotion.spring,
                width: _page.round() == i ? 22 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3.5),
                decoration: BoxDecoration(
                  color: _page.round() == i ? AppColors.blue : AppColors.fillStrong,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: AppButton(
            label: last ? t.continueLabel : t.next,
            onTap: () {
              if (last) {
                widget.onNext();
              } else {
                _pc.nextPage(duration: AppMotion.slow, curve: AppMotion.spring);
              }
            },
          ),
        ),
      ]),
    );
  }
}

/// Illustration 1: waveform turning into text, with "airplane mode" badge.
class _OfflineArt extends StatefulWidget {
  const _OfflineArt();

  @override
  State<_OfflineArt> createState() => _OfflineArtState();
}

class _OfflineArtState extends State<_OfflineArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return SizedBox(
          width: 260,
          height: 260,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: Container(
                decoration: ShapeDecoration(
                  color: AppColors.card,
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(46)),
                  shadows: cardShadow,
                ),
                padding: const EdgeInsets.all(26),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    height: 60,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 17; i++)
                          Container(
                            width: 5,
                            margin: const EdgeInsets.only(right: 6),
                            height: 10 + 44 * (0.5 + 0.5 * math.sin(t * math.pi * 2 + i * 0.55)).abs(),
                            decoration: BoxDecoration(
                              gradient: AppColors.brandGradient,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  for (var i = 0; i < 4; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FractionallySizedBox(
                        widthFactor: [0.95, 0.8, 0.9, 0.55][i] * (((t * 4) - i).clamp(0.0, 1.0) * 0.85 + 0.15),
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: i == 1 ? AppColors.blue.withValues(alpha: 0.85) : AppColors.creamDeep,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            Positioned(
              right: -14,
              top: -14,
              child: _Badge(icon: CupertinoIcons.airplane, color: AppColors.orange),
            ),
          ]),
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 58,
        height: 58,
        decoration: ShapeDecoration(
          color: color,
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(18)),
          shadows: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Icon(icon, color: CupertinoColors.white, size: 30),
      );
}

class _PrivacyArt extends StatefulWidget {
  const _PrivacyArt();

  @override
  State<_PrivacyArt> createState() => _PrivacyArtState();
}

class _PrivacyArtState extends State<_PrivacyArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return Stack(alignment: Alignment.center, children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 150.0 + i * 50 + t * 12,
                height: 150.0 + i * 50 + t * 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.blue.withValues(alpha: 0.16 - i * 0.04), width: 1.5),
                ),
              ),
            Container(
              width: 132,
              height: 132,
              decoration: ShapeDecoration(
                gradient: AppColors.brandGradient,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(40)),
                shadows: [BoxShadow(color: AppColors.brandB.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 14))],
              ),
              child: const Icon(CupertinoIcons.lock_shield_fill, color: CupertinoColors.white, size: 66),
            ),
            Positioned(
              right: 30,
              bottom: 40,
              child: Transform.scale(
                scale: 0.94 + t * 0.06,
                child: _Badge(icon: CupertinoIcons.wifi_slash, color: AppColors.red),
              ),
            ),
          ]);
        },
      );
}

class _LanguagesArt extends StatelessWidget {
  const _LanguagesArt();

  @override
  Widget build(BuildContext context) {
    Widget bubble(String text, Color c, double angle) => Transform.rotate(
          angle: angle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: ShapeDecoration(
              color: c,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(20)),
              shadows: [BoxShadow(color: c.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: Text(text, style: AppText.title3.copyWith(color: CupertinoColors.white)),
          ),
        );
    return SizedBox(
      width: 280,
      height: 260,
      child: Stack(children: [
        Positioned(left: 6, top: 18, child: _Float(delay: 0, child: bubble("Salom!", AppColors.blue, -0.08))),
        Positioned(right: 4, top: 70, child: _Float(delay: 400, child: bubble('Привет!', AppColors.red, 0.07))),
        Positioned(left: 40, bottom: 52, child: _Float(delay: 800, child: bubble('Hello!', AppColors.purple, 0.04))),
        Positioned(
          right: 30,
          bottom: 8,
          child: _Float(
            delay: 1200,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: ShapeDecoration(
                color: AppColors.card,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                shadows: cardShadow,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(CupertinoIcons.doc_text, size: 18, color: AppColors.blue),
                const SizedBox(width: 6),
                Text('TXT · SRT · VTT', style: AppText.subhead.copyWith(fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Float extends StatefulWidget {
  const _Float({required this.child, required this.delay});
  final Widget child;
  final int delay;

  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, -8 * Curves.easeInOut.transform(_c.value)), child: child),
        child: widget.child,
      );
}

// ---------------------------------------------------------------- model

class _ModelStep extends StatelessWidget {
  const _ModelStep({required this.onDone, required this.onBack});
  final VoidCallback onDone;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = L.t;
    final ready = app.activeModel != null;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        SizedBox(
          height: 48,
          child: Row(children: [
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              onPressed: onBack,
              child: const Icon(CupertinoIcons.chevron_back, size: 26),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              Text(t.pickModelTitle, style: AppText.largeTitle),
              const SizedBox(height: 10),
              Text(t.pickModelBody, style: AppText.callout.copyWith(color: AppColors.secondary, height: 1.45)),
              const SizedBox(height: 10),
              Row(children: [
                Icon(CupertinoIcons.wifi, size: 15, color: AppColors.secondary),
                const SizedBox(width: 6),
                Expanded(child: Text(t.wifiNote, style: AppText.footnote)),
              ]),
              const SizedBox(height: 20),
              for (final m in whisperModels) ModelCard(model: m),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.cream,
            border: Border(top: BorderSide(color: AppColors.separator, width: 0.5)),
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, 10 + MediaQuery.paddingOf(context).bottom),
          child: Column(children: [
            AppButton(label: t.start, onTap: ready ? onDone : null),
            CupertinoButton(
              onPressed: onDone,
              child: Text(t.later, style: AppText.body.copyWith(color: AppColors.blue)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Fade + rise entrance with stagger.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.child, this.delay = 0});
  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 650 + delay),
        curve: Interval(delay / (650 + delay), 1, curve: AppMotion.spring),
        builder: (context, v, child) => Opacity(
          opacity: v.clamp(0, 1),
          child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
        ),
        child: child,
      );
}
