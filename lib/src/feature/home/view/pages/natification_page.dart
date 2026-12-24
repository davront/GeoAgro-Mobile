import 'package:agro_employee_public/src/core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../core/widgets/load_error_banner.dart';
import '../../../../data/model/notification/notification_models.dart';
import '../../../home/vm/notifications_vm.dart';
import '../../../../data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import '../widgets/home_ui.dart';
import '../../../../core/utils/check_before_open.dart';

final notificationsVM = ChangeNotifierProvider<NotificationsVm>((ref) {
  return NotificationsVm(AppRepositoryImpl());
});

const _actionError = "Amalni bajarib bölmadi. Internetni tekşiring.";

class NatificationPage extends ConsumerStatefulWidget {
  const NatificationPage({super.key});

  @override
  ConsumerState<NatificationPage> createState() => _NatificationPageState();
}

class _NatificationPageState extends ConsumerState<NatificationPage> {
  late ScrollController _controller;
  // Каскад только для первой пачки: ListView пересоздаёт строки при
  // прокрутке, и без окна верхние снова проигрывали бы появление.
  DateTime? _listShownAt;

  /// Открытые тосты «Bekor qilish»: тост ошибки загрузки их бы заменил и
  /// отнял отмену — ждёт, пока они закроются. Счётчик, не флаг: новый тост
  /// открывается раньше, чем закрывается прежний.
  int _undoToasts = 0;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(notificationsVM).refresh();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function() action) async {
    AppRepositoryImpl.lastErrorMessage = null;
    final ok = await action();
    if (!ok && mounted) {
      AppSnackBar.error(context, message: AppRepositoryImpl.lastErrorMessage ?? _actionError);
    }
  }

  /// Убираем сразу, на сервер уходит, только если не нажали «Bekor qilish».
  void _delete(NotificationItem item) {
    final vm = ref.read(notificationsVM);
    final index = vm.removeLocal(item);
    if (index == -1) return;
    Future<void> commit() async {
      AppRepositoryImpl.lastErrorMessage = null;
      if (!await vm.delete(item.id)) {
        vm.restore(item, index);
        if (mounted) {
          AppSnackBar.error(context, message: AppRepositoryImpl.lastErrorMessage ?? _actionError);
        }
      }
    }

    // Удаляем по закрытию тоста, а не по таймеру: пока кнопка видна,
    // запрос не уходит.
    final toast = AppSnackBar.show(
      context,
      message: "Bildirişnoma öçirildi",
      actionLabel: AppStrings.buttonCancel,
      onAction: () => vm.restore(item, index),
    );
    if (toast == null) {
      commit();
      return;
    }
    setState(() => _undoToasts++);
    toast.closed.then((reason) {
      if (mounted) setState(() => _undoToasts--);
      if (reason != SnackBarClosedReason.action) commit();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(notificationsVM);
    final c = context.colors;
    final String state;
    final Widget body;
    if (vm.isLoading && vm.notifications.isEmpty) {
      state = 'loading';
      body = const PlantationSkeletonList(rows: 5);
    } else if (vm.notifications.isEmpty) {
      state = 'empty';
      final failed = vm.errorMessage != null;
      // После ошибки «пока нет» — неправда: причина в тосте, здесь — как повторить.
      body = FullHeightScroll(
        child: EmptyStateWidget(
          icon: Icons.notifications_off_outlined,
          message: failed
              ? AppStrings.pullToRefresh
              : "Hozirça bildirişnomalar yöq",
          subMessage: failed ? null : AppStrings.pullToRefresh,
        ),
      );
    } else {
      state = 'list';
      final count = vm.notifications.length;
      final shownAt = _listShownAt ??= DateTime.now();
      final stagger = DateTime.now().difference(shownAt) <
          const Duration(milliseconds: 600);
      // На широком экране — ограничение ширины, не grid: уведомления по
      // природе вертикальный лог событий.
      body = Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.getMaxContentWidth(context),
          ),
          child: ListView.builder(
            controller: _controller,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: listPadding(context),
            itemCount: count + (vm.hasMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == count) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.ms),
                  child: Center(
                    child: vm.isFetchingMore
                        ? SizedBox.square(
                            dimension: AppSpacing.minTouchTarget,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: c.accent),
                              ),
                            ),
                          )
                        : TextButton(
                            onPressed: () =>
                                _run(ref.read(notificationsVM).fetchMore),
                            child: const Text("Yana yuklaş"),
                          ),
                  ),
                );
              }
              final item = vm.notifications[index];
              return StaggerIn(
                key: ValueKey("notif_in_${item.id}"),
                index: index,
                enabled: stagger && index < 10,
                child: _NotificationTile(
                  item: item,
                  first: index == 0,
                  last: index == count - 1,
                  onRead: () =>
                      _run(() => ref.read(notificationsVM).markAsRead(item.id)),
                  onDelete: () => _delete(item),
                  onOpenPlantation: item.hasDeepLink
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

    return Scaffold(
      backgroundColor: c.background,
      appBar: CustomAppBarWidget(
        title: "Bildirişnomalar",
        canPop: true,
        actions: [
          AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.fast),
            child: vm.unreadCount > 0
                ? IconButton(
                    key: const ValueKey('read_all'),
                    tooltip: "Barçasini öqilgan deb belgilaş",
                    color: c.accent,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      _run(ref.read(notificationsVM).markAllAsRead);
                    },
                    icon: const Icon(Icons.done_all_rounded),
                  )
                : const SizedBox.shrink(key: ValueKey('none')),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      // Ошибка загрузки — тостом: список (или пустое состояние) остаётся,
      // повтор — pull-to-refresh.
      body: LoadErrorBanner(
        source: vm,
        error: vm.errorMessage,
        active: _undoToasts == 0,
        child: RefreshIndicator(
          onRefresh: () => ref.read(notificationsVM).refresh(),
          color: c.accent,
          backgroundColor: c.surfaceVariant,
          child: StateSwitcher(state: state, child: body),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationItem item;
  final bool first;
  final bool last;
  final VoidCallback onRead;
  final VoidCallback onDelete;
  final VoidCallback? onOpenPlantation;

  const _NotificationTile({
    required this.item,
    required this.first,
    required this.last,
    required this.onRead,
    required this.onDelete,
    this.onOpenPlantation,
  });

  IconData _iconForType() {
    switch (item.type) {
      case 'plantation_created':
        return Icons.add_circle_outline;
      case 'plantation_updated':
        return Icons.edit_note;
      case 'plantation_rejected':
        return Icons.cancel_outlined;
      case 'plantation_approved':
        return Icons.check_circle_outline;
      case 'plantation_deleted':
        return Icons.delete_outline;
      default:
        return item.isRead
            ? Icons.notifications_none
            : Icons.notifications_active;
    }
  }

  Color _colorForPriority(AdaptiveColors c) {
    switch (item.priority) {
      case 'high':
      case 'urgent':
        return c.statusRejectedText;
      case 'low':
        return c.textTertiary;
      default:
        return item.isRead ? c.textTertiary : c.statusPendingText;
    }
  }

  String? get _priorityLabel => switch (item.priority) {
        'urgent' => "Şoşilinç",
        'high' => "Muhim",
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = _colorForPriority(c);
    final meta = [
      if (item.typeDisplay.isNotEmpty) item.typeDisplay,
      if (_priorityLabel != null) _priorityLabel!,
      if (item.timeAgo.isNotEmpty) item.timeAgo,
    ].join(" · ");
    // Нажатие отмечает прочитанным и открывает плантацию, если есть ссылка.
    final VoidCallback? onTap = item.isRead && onOpenPlantation == null
        ? null
        : () {
            if (!item.isRead) onRead();
            onOpenPlantation?.call();
          };
    return Semantics(
      // Свайп недоступен TalkBack — то же удаление через действие.
      customSemanticsActions: {
        const CustomSemanticsAction(label: AppStrings.buttonDelete): onDelete,
      },
      child: Dismissible(
        key: ValueKey("notif_${item.id}"),
        background: ColoredBox(
          color: context.colors.destructive,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(Icons.delete_outline_rounded, color: Colors.white),
                Icon(Icons.delete_outline_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
        onDismissed: (_) => onDelete(),
        child: GroupedTile(
          first: first,
          last: last,
          dividerIndent: 68,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, AppSpacing.ms, AppSpacing.xs, AppSpacing.ms),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_iconForType(), size: 20, color: accent),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: AppTypography.bodyLarge(context).copyWith(
                          color: c.textPrimary,
                          fontWeight:
                              item.isRead ? FontWeight.w400 : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.message,
                        style: AppTypography.secondary(context)
                            .copyWith(color: c.textSecondary),
                      ),
                      if (item.type == 'plantation_rejected' &&
                          (item.moderationComment ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            "Moderator izohi: ${item.moderationComment}",
                            style: AppTypography.caption(context).copyWith(
                              color: c.statusRejectedText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      if (meta.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            meta,
                            style: AppTypography.caption(context).copyWith(
                              color: c.textTertiary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // Непрочитанное: кнопка «прочитать», исчезает после отметки.
                AnimatedScale(
                  scale: item.isRead ? 0 : 1,
                  duration: AppMotion.of(context, AppMotion.normal),
                  curve: AppMotion.easeOut,
                  child: ExcludeSemantics(
                    excluding: item.isRead,
                    child: IconButton(
                      tooltip: "Öqilgan deb belgilaş",
                      onPressed: item.isRead ? null : onRead,
                      icon: Icon(Icons.mark_email_read_outlined,
                          size: 20, color: c.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
