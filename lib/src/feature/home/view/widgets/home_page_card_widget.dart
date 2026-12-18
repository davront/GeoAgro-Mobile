import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../core/setting/setup.dart';
import '../../../../core/utils/date_utils.dart' as app_date;
import '../../../../data/model/plantation/plantations_list_model.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/controls.dart'
    show AppStatus;
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import '../../../../core/utils/plantation_status.dart';
import '../pages/home_page.dart';
import 'delete_confirmation_dialog.dart';
import 'edit_mode_sheet.dart';

class HomePageCardWidget extends StatelessWidget {
  final Result plantation;
  final bool showEditButton;

  /// Запись изменили или отправили на удаление — список перезагружается.
  final VoidCallback? onChanged;

  const HomePageCardWidget({
    super.key,
    required this.plantation,
    this.showEditButton = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Determine if current user is creator
    final matchesById =
        plantation.createdById != null && userId == plantation.createdById;
    final matchesByUsername = plantation.createdByUsername != null &&
        username != null &&
        plantation.createdByUsername == username;
    final isChecked = plantation.isChecked ?? false;
    final canEdit =
        showEditButton && (matchesById || matchesByUsername) && !isChecked;
    final farmerName = plantation.farmerName ?? "Nomaʼlum fermer";
    final farmerInn = plantation.farmerInn?.toString();
    final plantationId = plantation.id?.toString();
    final areaText = plantation.totalArea == null
        ? null
        : formatHectares(plantation.totalArea!);
    final chegaraAreaText =
        (plantation.chegaraArea != null && plantation.chegaraArea! > 0)
            ? formatHectares(plantation.chegaraArea!)
            : null;
    final createdAt = plantation.createdAt != null
        ? _formatCreatedAt(plantation.createdAt!)
        : null;
    final district = plantation.district?.name;
    final (statusLabel, statusColor) = _status(c);
    final comments = (plantation.moderationComments ?? [])
        .map((comment) => comment.text ?? '')
        .where((text) => text.isNotEmpty)
        .toList();

    const tabular = [FontFeature.tabularFigures()];
    final titleStyle =
        AppTypography.headlineSmall(context).copyWith(color: c.textPrimary);
    final secondary = AppTypography.secondary(context)
        .copyWith(color: c.textSecondary, fontFeatures: tabular);
    final meta = AppTypography.caption(context)
        .copyWith(color: c.textTertiary, fontFeatures: tabular);

    return InkWell(
      onTap: plantation.id == null
          ? null
          : () => context.push(
                "${AppRouteNames.home}${AppRouteNames.plantationView}",
                extra: plantation.id,
              ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.ms,
            AppSpacing.sm, canEdit ? 0 : AppSpacing.ms),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          farmerName,
                          style: titleStyle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (areaText != null) ...[
                        const SizedBox(width: AppSpacing.ms),
                        Text(
                          areaText,
                          style: titleStyle.copyWith(fontFeatures: tabular),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (district != null && district.isNotEmpty) district,
                      if (plantationId != null)
                        AppStrings.plantationNo(plantationId),
                    ].join(" · "),
                    style: secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (farmerInn != null)
                        "${AppStrings.fieldInn}\u00A0$farmerInn",
                      if (chegaraAreaText != null)
                        // Подпись и значение не разрываются переносом.
                        "Çegara\u00A0maydoni:\u00A0"
                            "${chegaraAreaText.replaceAll(' ', '\u00A0')}",
                    ].join(" · "),
                    style: meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  // Дата — своей строкой: на ts 1,3 не обрезается.
                  if (createdAt != null)
                    Text(
                      // Дата и время не разрываются переносом.
                      "Qöşilgan: ${createdAt.replaceAll(' ', '\u00A0')}",
                      style: meta,
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        statusLabel,
                        style: AppTypography.caption(context)
                            .copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                  if (comments.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _moderationNote(
                      context: context,
                      messages: comments,
                      color: statusColor,
                    ),
                  ],
                  if (canEdit)
                    // Текст «Tahrirlaş» — по левому краю строк выше: сдвиг на
                    // внутренний отступ кнопки, зона касания 48 dp остаётся.
                    Transform.translate(
                      offset: const Offset(-AppSpacing.sm, 0),
                      child: Row(
                        children: [
                          TextButton(
                            onPressed: () async {
                              if (plantation.id == null) return;
                              // Вдали от плантации «joyida» не сохранится —
                              // режим выбирают до заполнения формы.
                              final route = await showEditModeSheet(context);
                              if (route == null || !context.mounted) return;
                              final saved = await context.push<bool>(
                                "${AppRouteNames.home}$route",
                                extra: plantation.id,
                              );
                              if (saved == true) onChanged?.call();
                            },
                            style: _textButton(context, c.accent),
                            child: const Text("Tahrirlaş"),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          TextButton(
                            onPressed: plantation.id == null
                                ? null
                                : () => _showDeleteWithReasonDialog(
                                      context,
                                      plantation.id!,
                                    ),
                            style: _textButton(context, c.destructive),
                            child: const Text("Öçiriş"),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 22, color: c.textTertiary),
          ],
        ),
      ),
    );
  }

  ButtonStyle _textButton(BuildContext context, Color color) =>
      TextButton.styleFrom(
        foregroundColor: color,
        minimumSize:
            const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        textStyle: AppTypography.secondary(context)
            .copyWith(fontWeight: FontWeight.w600),
      );

  /// Подпись — общий [plantationStatus] (is_deleting список не отдаёт).
  /// Цвета — текстовые варианты, как в AppStatusChip: точка держит 3:1.
  (String, Color) _status(AdaptiveColors c) {
    final (label, status) = plantationStatus(
      isRejected: plantation.isRejected == true,
      isChecked: plantation.isChecked == true,
    );
    return (
      label,
      switch (status) {
        AppStatus.approved => c.statusApprovedText,
        AppStatus.rejected => c.statusRejectedText,
        _ => c.statusPendingText,
      },
    );
  }

  Widget _moderationNote({
    required BuildContext context,
    required List<String> messages,
    required Color color,
  }) {
    final c = context.colors;
    // Плашка цвета статуса: без неё причина отказа читалась как часть
    // следующей карточки.
    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.ms, AppSpacing.sm + 2, AppSpacing.ms, AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child:
                Icon(Icons.chat_bubble_outline_rounded, size: 16, color: color),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Moderator izohi",
                  style: AppTypography.labelSmall(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                for (final message in messages)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      "• $message",
                      style: AppTypography.caption(context)
                          .copyWith(color: c.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Как в очереди: момент времени в часовом поясе устройства, с «Z» и
  /// любым смещением одинаково.
  String _formatCreatedAt(String raw) {
    try {
      return app_date.DateUtils.formatDateTime(DateTime.parse(raw).toLocal());
    } catch (_) {
      return raw;
    }
  }

  /// Диалог удаления с причиной. Кнопка есть только у неподтверждённых
  /// (canEdit требует !isChecked).
  void _showDeleteWithReasonDialog(BuildContext context, int plantationId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return DeleteConfirmationDialog(
          onConfirm: (reason) async {
            Navigator.of(dialogContext).pop();
            if (!context.mounted) return;
            _deletePlantationWithReason(context, plantationId, reason);
          },
          onCancel: () => Navigator.of(dialogContext).pop(),
        );
      },
    );
  }

  Future<void> _deletePlantationWithReason(
    BuildContext context,
    int plantationId,
    String reason,
  ) async {
    // Индикатор поверх экрана, пока идёт запрос. «Назад» его не закрывает.
    // Снимаем именно этот маршрут, а не верхний: за время запроса сверху
    // может лечь диалог обновления или router.go(login) снимет всё сам.
    final navigator = Navigator.of(context, rootNavigator: true);
    final progress = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Semantics(
            label: "Öçirilmoqda",
            liveRegion: true,
            child: const CircularProgressIndicator(),
          ),
        ),
      ),
    );
    navigator.push(progress);

    final vm = ProviderScope.containerOf(context, listen: false)
        .read(homePageVM.notifier);
    bool result = false;
    try {
      result = await vm.deletePlantationPermanently(
        id: plantationId,
        reason: reason,
      );
    } catch (e) {
      debugPrint("Delete plantation error: $e");
    }
    if (progress.isActive) navigator.removeRoute(progress);
    // Успешное удаление убирает карточку из списка, и её context уже снят —
    // тост показываем от навигатора, иначе результат не увидеть.
    final toastContext = navigator.context;
    if (result) onChanged?.call();
    if (!toastContext.mounted) return;

    if (result) {
      AppSnackBar.success(toastContext,
          message: vm.deletMessage ?? "Öçiriş sörovi moderatsiyaga yuborildi");
    } else {
      AppSnackBar.error(toastContext,
          message: vm.deletMessage ?? "Öçirişda xatolik yuz berdi");
    }
  }
}
