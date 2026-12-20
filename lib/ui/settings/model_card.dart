import 'package:cupertino_ui/cupertino_ui.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../services/catalog.dart';
import '../../services/model_manager.dart';
import '../widgets/common.dart';

/// A selectable model card with download / progress / select / delete states.
class ModelCard extends StatelessWidget {
  const ModelCard({super.key, required this.model, this.allowDelete = false});
  final WhisperModel model;
  final bool allowDelete;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final mm = app.models;
    final st = mm.status(model.id);
    final active = app.settings.activeModel == model.id && st.state == ModelState.ready;
    final t = L.t;

    void select() {
      app.settings.activeModel = model.id;
      haptic(context, HapticKind.selection);
    }

    void startDownload() {
      mm.download(model).then((_) {
        if (mm.isReady(model.id) && app.activeModel == null) {
          app.settings.activeModel = model.id;
        }
      });
    }

    Future<void> deleteModel() async {
      final ok = await confirmDestructive(context,
          title: t.deleteModelTitle, body: t.deleteModelBody, action: t.delete, cancel: t.cancel);
      if (!ok) return;
      await mm.delete(model.id);
      if (app.settings.activeModel == model.id) {
        final d = mm.downloaded;
        app.settings.activeModel = d.isEmpty ? null : d.first.id;
      }
    }

    Widget action;
    switch (st.state) {
      case ModelState.none:
        action = PillButton(label: t.download, icon: CupertinoIcons.arrow_down, onTap: startDownload);
      case ModelState.paused:
        action = PillButton(label: t.resume, icon: CupertinoIcons.arrow_down, onTap: startDownload);
      case ModelState.failed:
        action = PillButton(label: t.retry, icon: CupertinoIcons.refresh, color: AppColors.red, onTap: startDownload);
      case ModelState.downloading:
        action = Pressable(
          onTap: () => mm.pause(model.id),
          scale: 0.88,
          child: ProgressRing(
            value: st.progress,
            size: 34,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: AppColors.blue, borderRadius: BorderRadius.circular(2.5)),
            ),
          ),
        );
      case ModelState.ready:
        action = active
            ? Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: AppColors.blue, shape: BoxShape.circle),
                child: const Icon(CupertinoIcons.checkmark_alt, color: CupertinoColors.white, size: 19),
              )
            : PillButton(label: t.use, onTap: select, filled: true);
    }

    final canDelete = allowDelete && st.state != ModelState.none && st.state != ModelState.downloading;
    final showProgress = st.state == ModelState.downloading ||
        st.state == ModelState.paused ||
        st.state == ModelState.failed;

    return Pressable(
      scale: 0.985,
      haptics: null,
      onTap: st.state == ModelState.ready && !active ? select : null,
      onLongPress: canDelete ? deleteModel : null,
      child: AnimatedContainer(
        duration: AppMotion.medium,
        curve: AppMotion.spring,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: ShapeDecoration(
          color: AppColors.card,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: active ? AppColors.blue : const Color(0x00000000),
              width: active ? 1.6 : 0,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(model.name, style: AppText.headline),
                          if (model.recommended)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: const ShapeDecoration(
                                gradient: AppColors.brandGradient,
                                shape: StadiumBorder(),
                              ),
                              child: Text(t.recommended,
                                  style: AppText.caption2.copyWith(color: CupertinoColors.white)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${formatBytes(model.totalBytes)} · ${t.needsRam(model.minRamGb)}',
                        style: AppText.footnote,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (canDelete) ...[
                  CircleIconButton(
                    icon: CupertinoIcons.trash,
                    color: AppColors.red,
                    size: 32,
                    iconSize: 16,
                    onTap: deleteModel,
                  ),
                  const SizedBox(width: 8),
                ],
                AnimatedSwitcher(
                  duration: AppMotion.fast,
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
                  child: KeyedSubtree(key: ValueKey('${st.state}-$active'), child: action),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(children: [
              Text(t.speed, style: AppText.caption),
              const SizedBox(width: 8),
              DotMeter(value: model.speed, color: AppColors.green),
              const Spacer(),
              Text(t.accuracy, style: AppText.caption),
              const SizedBox(width: 8),
              DotMeter(value: model.accuracy, color: AppColors.blue),
            ]),
            AnimatedSize(
              duration: AppMotion.medium,
              curve: AppMotion.spring,
              child: showProgress
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ProgressBar(
                            value: st.progress,
                            color: st.state == ModelState.failed ? AppColors.red : AppColors.blue,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            st.state == ModelState.failed
                                ? t.downloadFailed
                                : '${formatBytes(st.received)} / ${formatBytes(st.total)}'
                                    '${st.state == ModelState.downloading && st.speed > 0 ? ' · ${formatBytes(st.speed)}/s' : ''}',
                            style: AppText.caption.copyWith(
                              color: st.state == ModelState.failed ? AppColors.red : AppColors.secondary,
                              fontFeatures: AppText.tabular,
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}
