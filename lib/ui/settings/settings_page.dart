import 'package:cupertino_ui/cupertino_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../services/catalog.dart';
import '../widgets/common.dart';
import 'model_card.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int? _used;

  @override
  void initState() {
    super.initState();
    _refreshUsage();
  }

  Future<void> _refreshUsage() async {
    final app = AppScope.read(context);
    final v = await app.models.usedBytes();
    if (mounted) setState(() => _used = v);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final t = L.t;
    final uiNames = {'uz': "O'zbekcha", 'en': 'English', 'ru': 'Русский'};

    return CupertinoPageScaffold(
      backgroundColor: AppColors.cream,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(t.settings),
            previousPageTitle: 'Audioform',
            backgroundColor: AppColors.bar,
            border: null,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 22),
              child: Padding(
                padding: EdgeInsets.zero,
                child: Row(children: [
                  const BrandMark(size: 60),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Audioform', style: AppText.title3),
                      const SizedBox(height: 2),
                      Text(t.offlineBadge, style: AppText.footnote),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Section(header: t.models, children: [
              SettingsRow(
                leading: IconTile(CupertinoIcons.sparkles, AppColors.purple),
                title: t.activeModel,
                value: app.activeModel?.name.replaceAll('Whisper ', '') ?? t.none,
                onTap: () async {
                  await Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const ModelsPage()));
                  _refreshUsage();
                },
              ),
              SettingsRow(
                leading: IconTile(CupertinoIcons.archivebox_fill, AppColors.secondary),
                title: t.storageUsed,
                value: _used == null ? '…' : formatBytes(_used!),
                chevron: false,
              ),
            ]),
          ),
          SliverToBoxAdapter(
            child: Section(header: t.transcription, children: [
              SettingsRow(
                leading: IconTile(CupertinoIcons.globe, AppColors.blue),
                title: t.defaultSpeechLanguage,
                value: speechLanguageName(s.speechLanguage),
                onTap: () async {
                  final v = await showChoiceSheet<String>(
                    context,
                    title: t.defaultSpeechLanguage,
                    selected: s.speechLanguage,
                    options: [for (final (code, _) in speechLanguages) (code, speechLanguageName(code), null)],
                  );
                  if (v != null) s.speechLanguage = v;
                },
              ),
              SettingsRow(
                leading: IconTile(CupertinoIcons.bolt_fill, AppColors.orange),
                title: t.autoTranscribe,
                chevron: false,
                trailing: CupertinoSwitch(
                  value: s.autoTranscribe,
                  activeTrackColor: AppColors.green,
                  onChanged: (v) => s.autoTranscribe = v,
                ),
              ),
              SettingsRow(
                leading: IconTile(CupertinoIcons.sun_max_fill, AppColors.red),
                title: t.keepAwake,
                chevron: false,
                trailing: CupertinoSwitch(
                  value: s.keepAwake,
                  activeTrackColor: AppColors.green,
                  onChanged: (v) => s.keepAwake = v,
                ),
              ),
            ]),
          ),
          SliverToBoxAdapter(
            child: Section(header: t.general, children: [
              SettingsRow(
                leading: IconTile(CupertinoIcons.textformat, AppColors.blue),
                title: t.appLanguage,
                value: uiNames[L.t.code],
                onTap: () async {
                  final v = await showChoiceSheet<String>(
                    context,
                    title: t.appLanguage,
                    selected: L.t.code,
                    options: [for (final e in uiNames.entries) (e.key, e.value, null)],
                  );
                  if (v != null) s.uiLanguage = v;
                },
              ),
              SettingsRow(
                leading: IconTile(CupertinoIcons.circle_lefthalf_fill, AppColors.label.withValues(alpha: 0.85)),
                title: t.appearance,
                value: switch (s.themeMode) {
                  'light' => t.themeLight,
                  'dark' => t.themeDark,
                  _ => t.themeSystem,
                },
                onTap: () async {
                  final v = await showChoiceSheet<String>(
                    context,
                    title: t.appearance,
                    selected: s.themeMode,
                    options: [
                      ('system', t.themeSystem, null),
                      ('light', t.themeLight, null),
                      ('dark', t.themeDark, null),
                    ],
                  );
                  if (v != null) s.themeMode = v;
                },
              ),
              SettingsRow(
                leading: IconTile(CupertinoIcons.hand_point_right_fill, AppColors.green),
                title: t.haptics,
                chevron: false,
                trailing: CupertinoSwitch(
                  value: s.haptics,
                  activeTrackColor: AppColors.green,
                  onChanged: (v) => s.haptics = v,
                ),
              ),
            ]),
          ),
          SliverToBoxAdapter(
            child: Section(
              header: t.about,
              footer: t.privacyText,
              children: [
                SettingsRow(
                  leading: IconTile(CupertinoIcons.lock_shield_fill, AppColors.blue),
                  title: t.privateOnDevice,
                  chevron: false,
                  trailing: Icon(CupertinoIcons.checkmark_seal_fill, color: AppColors.green, size: 22),
                ),
                SettingsRow(
                  leading: IconTile(CupertinoIcons.info, AppColors.secondary),
                  title: t.version,
                  value: '1.0.1',
                  chevron: false,
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: 30 + MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }
}

class ModelsPage extends StatelessWidget {
  const ModelsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = L.t;
    final downloaded = whisperModels.where((m) => app.models.isReady(m.id)).toList();
    final rest = whisperModels.where((m) => !app.models.isReady(m.id)).toList();
    Widget header(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
          child: Text(s.toUpperCase(), style: AppText.footnote),
        );
    return CupertinoPageScaffold(
      backgroundColor: AppColors.cream,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(t.models),
            previousPageTitle: t.settings,
            backgroundColor: AppColors.bar,
            border: null,
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
            sliver: SliverList.list(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 18),
                child: Text(t.modelsFooter, style: AppText.subhead.copyWith(color: AppColors.secondary)),
              ),
              if (downloaded.isNotEmpty) ...[
                header(t.downloadedModels),
                for (final m in downloaded) ModelCard(model: m, allowDelete: true),
                const SizedBox(height: 10),
              ],
              if (rest.isNotEmpty) ...[
                header(t.availableModels),
                for (final m in rest) ModelCard(model: m, allowDelete: true),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}
