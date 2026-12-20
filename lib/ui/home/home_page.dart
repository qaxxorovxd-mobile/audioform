import 'dart:ui' show ImageFilter;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../services/app_state.dart';
import '../../services/store.dart';
import '../detail/detail_page.dart';
import '../recorder/recorder_page.dart';
import '../settings/settings_page.dart';
import '../widgets/common.dart';

String formatDay(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return L.t.today;
  if (diff == 1) return L.t.yesterday;
  final months = switch (L.t.code) {
    'uz' => const ['yan', 'fev', 'mar', 'apr', 'may', 'iyn', 'iyl', 'avg', 'sen', 'okt', 'noy', 'dek'],
    'ru' => const ['янв', 'фев', 'мар', 'апр', 'мая', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'],
    _ => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
  };
  final s = '${d.day} ${months[d.month - 1]}';
  return d.year == now.year ? s : '$s ${d.year}';
}

String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  String _query = '';
  int _filter = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _import(RecSource source) async {
    final app = AppScope.read(context);
    try {
      final files = await FilePicker.pickFiles(
        type: source == RecSource.video ? FileType.video : FileType.audio,
      );
      if (files.isEmpty) return;
      final f = files.first;
      var path = f.path;
      if (path == null) {
        final tmp = await getTemporaryDirectory();
        path = p.join(tmp.path, 'import_${DateTime.now().millisecondsSinceEpoch}${p.extension(f.name)}');
        await f.xFile.saveTo(path);
      }
      final r = await app.importFile(path, f.name, source);
      if (!mounted) return;
      _open(r);
    } catch (e) {
      if (!mounted) return;
      showToast(context, L.t.importFailed, icon: CupertinoIcons.exclamationmark_triangle_fill);
    }
  }

  void _open(Recording r) {
    Navigator.of(context).push(CupertinoPageRoute(builder: (_) => DetailPage(id: r.id)));
  }

  Future<void> _record() async {
    final r = await Navigator.of(context).push<Recording>(RecorderRoute());
    if (r != null && mounted) _open(r);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = L.t;
    var list = app.recordings;
    if (_filter == 1) list = list.where((r) => r.favorite).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((r) => r.title.toLowerCase().contains(q) || r.text.toLowerCase().contains(q))
          .toList();
    }

    // Group by day.
    final groups = <String, List<Recording>>{};
    for (final r in list) {
      groups.putIfAbsent(formatDay(r.createdAt), () => []).add(r);
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return CupertinoPageScaffold(
      backgroundColor: AppColors.cream,
      child: Stack(children: [
        CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            CupertinoSliverNavigationBar(
              largeTitle: const Text('Audioform'),
              backgroundColor: AppColors.bar,
              border: null,
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => Navigator.of(context)
                    .push(CupertinoPageRoute(builder: (_) => const SettingsPage())),
                child: Icon(CupertinoIcons.gear_alt, size: 24, color: AppColors.blue),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: CupertinoSearchTextField(
                  controller: _search,
                  placeholder: t.search,
                  backgroundColor: AppColors.fill,
                  borderRadius: BorderRadius.circular(11),
                  style: AppText.body,
                  placeholderStyle: AppText.body.copyWith(color: AppColors.secondary),
                  itemColor: AppColors.secondary,
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
            ),
            if (app.recordings.any((r) => r.favorite) || _filter == 1)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: CupertinoSlidingSegmentedControl<int>(
                    groupValue: _filter,
                    backgroundColor: AppColors.fill,
                    thumbColor: AppColors.dark ? AppColors.fillStrong : AppColors.card,
                    onValueChanged: (v) {
                      haptic(context, HapticKind.selection);
                      setState(() => _filter = v ?? 0);
                    },
                    children: {
                      0: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(t.all, style: AppText.footnote.copyWith(color: AppColors.label, fontWeight: FontWeight.w600)),
                      ),
                      1: Text(t.favorites, style: AppText.footnote.copyWith(color: AppColors.label, fontWeight: FontWeight.w600)),
                    },
                  ),
                ),
              ),
            if (app.activeModel == null)
              SliverToBoxAdapter(
                child: _NoModelBanner(onTap: () {
                  Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const ModelsPage()));
                }),
              ),
            if (list.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(searching: _query.isNotEmpty || _filter == 1),
              )
            else
              for (final e in groups.entries) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(32, 14, 32, 7),
                    child: Text(e.key.toUpperCase(), style: AppText.footnote),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRSuperellipse(
                      borderRadius: BorderRadius.circular(16),
                      child: ColoredBox(
                        color: AppColors.card,
                        child: Column(children: [
                          for (var i = 0; i < e.value.length; i++)
                            _RecordingTile(
                              key: ValueKey(e.value[i].id),
                              rec: e.value[i],
                              last: i == e.value.length - 1,
                              onOpen: () => _open(e.value[i]),
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ],
            SliverToBoxAdapter(child: SizedBox(height: 120 + bottomInset)),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _ActionDock(
            onRecord: _record,
            onAudio: () => _import(RecSource.audio),
            onVideo: () => _import(RecSource.video),
          ),
        ),
      ]),
    );
  }
}

class _NoModelBanner extends StatelessWidget {
  const _NoModelBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Pressable(
          onTap: onTap,
          scale: 0.98,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: ShapeDecoration(
              color: AppColors.blueSoft,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Row(children: [
              Icon(CupertinoIcons.arrow_down_circle_fill, color: AppColors.blue, size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text(L.t.noModelBanner, style: AppText.subhead.copyWith(fontWeight: FontWeight.w500))),
              Icon(CupertinoIcons.chevron_forward, size: 15, color: AppColors.blue),
            ]),
          ),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.searching});
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final t = L.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 10, 40, 150),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (searching)
          Icon(CupertinoIcons.search, size: 44, color: AppColors.tertiary)
        else
          Icon(CupertinoIcons.waveform, size: 52, color: AppColors.tertiary),
        const SizedBox(height: 16),
        Text(searching ? t.noResults : t.emptyTitle, style: AppText.title3, textAlign: TextAlign.center),
        if (!searching) ...[
          const SizedBox(height: 6),
          Text(t.emptyBody, textAlign: TextAlign.center, style: AppText.subhead.copyWith(color: AppColors.secondary)),
          const SizedBox(height: 18),
          Text(t.offlineBadge, style: AppText.caption.copyWith(color: AppColors.tertiary)),
        ],
      ]),
    );
  }
}

class _RecordingTile extends StatelessWidget {
  const _RecordingTile({super.key, required this.rec, required this.onOpen, required this.last});
  final Recording rec;
  final VoidCallback onOpen;
  final bool last;

  Future<void> _menu(BuildContext context) async {
    final app = AppScope.read(context);
    final t = L.t;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(rec.title),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              app.toggleFavorite(rec);
            },
            child: Text(rec.favorite ? t.unfavorite : t.favorite),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.pop(ctx);
              final name = await showRenameDialog(context, rec.title);
              if (name != null) app.rename(rec, name);
            },
            child: Text(t.rename),
          ),
          if (rec.segments.isNotEmpty)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.pop(ctx);
                app.export(rec, ExportFormat.txt);
              },
              child: Text(t.exportTxt),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              app.shareAudio(rec);
            },
            child: Text(t.shareAudio),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await confirmDestructive(context,
                  title: t.deleteTitle, body: t.deleteBody, action: t.delete, cancel: t.cancel);
              if (ok) app.delete(rec);
            },
            child: Text(t.delete),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = L.t;
    final processing = rec.status == RecStatus.processing;
    final (statusText, statusColor) = switch (rec.status) {
      RecStatus.processing => (t.statusProcessing((rec.progress * 100).round()), AppColors.blue),
      RecStatus.queued => (t.statusQueued, AppColors.orange),
      RecStatus.failed => (t.statusFailed, AppColors.red),
      RecStatus.idle => (t.statusIdle, AppColors.secondary),
      RecStatus.done => (rec.text.isEmpty ? t.noSpeech : rec.text, AppColors.secondary),
    };
    final sourceIcon = switch (rec.source) {
      RecSource.mic => CupertinoIcons.mic_fill,
      RecSource.audio => CupertinoIcons.music_note,
      RecSource.video => CupertinoIcons.videocam_fill,
    };

    return Dismissible(
      key: ValueKey('d-${rec.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => confirmDestructive(context,
          title: t.deleteTitle, body: t.deleteBody, action: t.delete, cancel: t.cancel),
      onDismissed: (_) => app.delete(rec),
      background: Container(
        color: AppColors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(CupertinoIcons.trash_fill, color: AppColors.white),
      ),
      child: _PressRow(
        onTap: onOpen,
        onLongPress: () => _menu(context),
        child: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Row(children: [
            SizedBox(
              width: 34,
              height: 34,
              child: processing
                  ? ProgressRing(value: rec.progress, size: 30)
                  : Container(
                      decoration: BoxDecoration(
                        color: rec.source == RecSource.mic ? AppColors.redSoft : AppColors.blueSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(sourceIcon,
                          size: 16, color: rec.source == RecSource.mic ? AppColors.red : AppColors.blue),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(0, 11, 14, 11),
                decoration: BoxDecoration(
                  border: last ? null : Border(bottom: BorderSide(color: AppColors.separator, width: 0.5)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(rec.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(fontWeight: FontWeight.w600, fontSize: 16)),
                    ),
                    if (rec.favorite)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(CupertinoIcons.heart_fill, size: 12, color: AppColors.red),
                      ),
                    const SizedBox(width: 8),
                    Text(formatDuration(rec.duration),
                        style: AppText.footnote.copyWith(fontFeatures: AppText.tabular)),
                  ]),
                  const SizedBox(height: 2),
                  Row(children: [
                    Expanded(
                      child: Text(
                        statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.footnote.copyWith(
                          color: statusColor,
                          fontWeight: rec.status == RecStatus.done ? FontWeight.w400 : FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(formatTime(rec.createdAt),
                        style: AppText.footnote.copyWith(color: AppColors.tertiary, fontFeatures: AppText.tabular)),
                  ]),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// List row with the iOS pressed-highlight (no scaling inside grouped lists).
class _PressRow extends StatefulWidget {
  const _PressRow({required this.child, required this.onTap, required this.onLongPress});
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  State<_PressRow> createState() => _PressRowState();
}

class _PressRowState extends State<_PressRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        onLongPress: () {
          setState(() => _down = false);
          haptic(context, HapticKind.medium);
          widget.onLongPress();
        },
        child: AnimatedContainer(
          duration: Duration(milliseconds: _down ? 0 : 280),
          color: _down ? AppColors.cardPressed : AppColors.card,
          child: widget.child,
        ),
      );
}

/// Floating glass dock: import audio · record · import video.
class _ActionDock extends StatelessWidget {
  const _ActionDock({required this.onRecord, required this.onAudio, required this.onVideo});
  final VoidCallback onRecord;
  final VoidCallback onAudio;
  final VoidCallback onVideo;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return IgnorePointer(
      ignoring: false,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.cream.withValues(alpha: 0), AppColors.cream.withValues(alpha: 0.92), AppColors.cream],
            stops: const [0, 0.5, 1],
          ),
        ),
        padding: EdgeInsets.fromLTRB(24, 28, 24, 12 + bottom),
        child: Center(
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(36),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: ShapeDecoration(
                  color: AppColors.glass,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(36),
                    side: BorderSide(color: AppColors.separator, width: 0.5),
                  ),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _DockIcon(icon: CupertinoIcons.music_note_2, onTap: onAudio),
                  const SizedBox(width: 14),
                  _RecordButton(onTap: onRecord),
                  const SizedBox(width: 14),
                  _DockIcon(icon: CupertinoIcons.film, onTap: onVideo),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockIcon extends StatelessWidget {
  const _DockIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.88,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(icon, size: 23, color: AppColors.blue),
        ),
      );
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.88,
        haptics: HapticKind.medium,
        child: Container(
          width: 60,
          height: 60,
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.label.withValues(alpha: 0.12), width: 2.5),
          ),
          child: Container(
            decoration: BoxDecoration(color: AppColors.red, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.mic_fill, color: AppColors.white, size: 22),
          ),
        ),
      );
}

Future<String?> showRenameDialog(BuildContext context, String current) {
  final c = TextEditingController(text: current);
  c.selection = TextSelection(baseOffset: 0, extentOffset: current.length);
  return showCupertinoDialog<String>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(L.t.rename),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          controller: c,
          autofocus: true,
          clearButtonMode: OverlayVisibilityMode.editing,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
      ),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: Text(L.t.cancel)),
        CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx, c.text), child: Text(L.t.save)),
      ],
    ),
  );
}

