import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../design_system/components/banners.dart';
import '../../../../../design_system/tokens/motion.dart';
import '../../../../../design_system/tokens/radii.dart';
import '../../../../../design_system/tokens/spacing.dart';
import '../../../../../design_system/tokens/typography.dart';
import '../../../../../localization/app_strings.dart';
import '../../../../core/queue/upload_queue_provider.dart';
import '../../../../core/queue/upload_queue_service.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../data/model/queue/queue_item_model.dart';
import '../../../home/view/widgets/home_ui.dart';
import '../../../../core/utils/check_before_open.dart';

class QueueScreen extends ConsumerStatefulWidget {
  const QueueScreen({super.key});

  @override
  ConsumerState<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends ConsumerState<QueueScreen> {
  // Каскад только при первом показе: ListView пересоздаёт строки при
  // прокрутке, и без окна верхние снова проигрывали бы появление.
  final _shownAt = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(uploadQueueServiceProvider);
    final items = queue.items;
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: const CustomAppBarWidget(title: "Yuboriş navbati", canPop: true),
      body: StateSwitcher(
        state: items.isEmpty ? 'empty' : 'list',
        child: items.isEmpty
            ? const EmptyStateWidget(
                icon: Icons.cloud_upload_outlined,
                message: "Navbat böş",
                subMessage: "Internetsiz saqlangan maʼlumotlar şu yerda "
                    "körinadi",
              )
            : ListView.separated(
                padding: listPadding(context),
                itemCount: items.length + 1,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.ms),
                itemBuilder: (context, index) {
                  if (index == 0) return _QueueHint(online: queue.isOnline);
                  final item = items[index - 1];
                  return StaggerIn(
                    key: ValueKey(item.id),
                    index: index,
                    enabled: index < 10 &&
                        DateTime.now().difference(_shownAt) <
                            const Duration(milliseconds: 600),
                    child: _QueueItemCard(
                      item: item,
                      onRetry: () => _retry(context, queue, item),
                      onDelete: () => _confirmDelete(context, queue, item),
                      onOpen: item.status == QueueItemStatus.done &&
                              item.plantationId != null
                          ? () => pushPlantation<void>(
                                context,
                                AppRouteNames.plantationView,
                                item.plantationId!,
                              )
                          : null,
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _retry(
    BuildContext context,
    UploadQueueService queue,
    QueueItem item,
  ) async {
    // Без сети запуск сразу закончился бы новой ошибкой.
    if (!queue.isOnline) {
      AppSnackBar.error(context, message: AppStrings.queueOffline);
      return;
    }
    await queue.retryNow(item.id);
    HapticFeedback.lightImpact();
    if (context.mounted) {
      AppSnackBar.info(context, message: AppStrings.queueRetryStarted);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    UploadQueueService queue,
    QueueItem item,
  ) async {
    // Отправленная уже на сервере — убираем из списка без предупреждения
    // о потере данных.
    final confirmed = item.status == QueueItemStatus.done ||
        await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text("Öçiriş"),
                content: const Text(
                    "Bu yozuv navbatdan butunlay öçiriladi, maʼlumotlar qayta tiklanmaydi. Davom etasizmi?"),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text("Bekor qiliş"),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: TextButton.styleFrom(
                        foregroundColor: ctx.colors.destructive),
                    child: const Text("Öçiriş"),
                  ),
                ],
              ),
            ) ==
            true;
    if (confirmed) {
      await queue.deleteItem(item.id);
      if (context.mounted) {
        AppSnackBar.success(context, message: AppStrings.queueDeleted);
      }
    }
  }
}

/// Объясняет, что очередь уйдёт сама; без сети — предупреждает.
class _QueueHint extends StatelessWidget {
  final bool online;

  const _QueueHint({required this.online});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.normal),
      child: Row(
        key: ValueKey(online),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            online ? Icons.info_outline_rounded : Icons.wifi_off_rounded,
            size: 20,
            color: online ? c.textTertiary : c.statusPendingText,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Semantics(
              liveRegion: !online,
              child: Text(
                online ? AppStrings.queueHint : AppStrings.queueOffline,
                style: AppTypography.secondary(context)
                    .copyWith(color: c.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueItemCard extends StatelessWidget {
  final QueueItem item;
  final VoidCallback onRetry;
  final VoidCallback onDelete;
  final VoidCallback? onOpen;

  const _QueueItemCard({
    required this.item,
    required this.onRetry,
    required this.onDelete,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // После успешной отправки id уже известен (для create — только
    // после ответа сервера) — показываем его вместо статичного лейбла.
    final label = item.plantationId != null
        ? AppStrings.plantationTitle(item.plantationId)
        : item.displayLabel ?? "Yangi plantatsiya";
    final dateStr =
        DateFormat('dd.MM.yyyy HH:mm').format(item.collectedAt.toLocal());
    // queued с ошибкой — сервер не ответил при живой сети: сама очередь
    // может долго не перезапуститься, даём те же действия, что и failed.
    final failed = item.status == QueueItemStatus.failed ||
        (item.status == QueueItemStatus.queued && item.lastError != null);
    final done = item.status == QueueItemStatus.done;
    final meta = AppTypography.secondary(context).copyWith(
      color: colors.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final duration = AppMotion.of(context, AppMotion.normal);

    return Material(
      color: colors.surfaceVariant,
      borderRadius: BorderRadius.circular(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            failed || done ? AppSpacing.ms : AppSpacing.md,
          ),
          child: AnimatedSize(
            duration: duration,
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: AppTypography.headlineSmall(context)
                            .copyWith(color: colors.textPrimary),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.ms),
                    AnimatedSwitcher(
                      duration: duration,
                      child: _StatusChip(
                          key: ValueKey(item.status), status: item.status),
                    ),
                    if (onOpen != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Icon(Icons.chevron_right_rounded,
                          size: 22, color: colors.textTertiary),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(dateStr, style: meta),
                    if (item.images.isNotEmpty) ...[
                      Text("·", style: meta),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.image_outlined,
                              size: 18, color: colors.textTertiary),
                          const SizedBox(width: AppSpacing.xs),
                          Text("${item.images.length} ta rasm", style: meta),
                        ],
                      ),
                    ],
                  ],
                ),
                // Плантация уже на сервере — заново создавать её вручную не надо.
                if (item.isFollowUpOnly && !done) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(AppStrings.queueFollowUpPending, style: meta),
                ],
                if (item.status == QueueItemStatus.uploading) ...[
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: colors.accent,
                      backgroundColor: colors.fieldFill,
                    ),
                  ),
                ],
                if (failed && item.lastError != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    item.lastError!,
                    style: AppTypography.secondary(context)
                        .copyWith(color: colors.error),
                  ),
                ],
                if (failed || done) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      if (failed)
                        _pill(context, Icons.refresh_rounded, colors.accent,
                            "Qayta yuboriş", onRetry),
                      _pill(context, Icons.delete_outline_rounded,
                          colors.destructive, "Öçiriş", onDelete),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Цвет — на иконке, подпись textPrimary ради контраста.
  Widget _pill(BuildContext context, IconData icon, Color iconColor,
      String label, VoidCallback onPressed) {
    final c = context.colors;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: c.textPrimary,
        backgroundColor: c.fieldFill,
        minimumSize:
            const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const StadiumBorder(),
        textStyle: AppTypography.secondary(context)
            .copyWith(fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 20, color: iconColor),
      label: Text(label),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final QueueItemStatus status;

  const _StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (label, color, icon) = switch (status) {
      QueueItemStatus.queued => (
          "Navbatda",
          c.statusPendingText,
          Icons.schedule_rounded
        ),
      QueueItemStatus.uploading => (
          "Yuborilmoqda",
          c.accent,
          Icons.arrow_circle_up_rounded
        ),
      QueueItemStatus.failed => (
          "Xatolik",
          c.statusRejectedText,
          Icons.warning_amber_rounded
        ),
      QueueItemStatus.done => (
          "Yuborildi",
          c.accent,
          Icons.check_circle_rounded
        ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: AppTypography.labelSmall(context).copyWith(
            // Цвет статуса — на иконке; текст нейтральный ради контраста.
            color: c.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
