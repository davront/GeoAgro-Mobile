import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../../data/model/plantation/plantations_list_model.dart';
import 'home_ui.dart';

/// Пустой результат поиска.
const searchEmptyMessage = "Qidiruv böyiça heç narsa topilmadi";

/// loading → error → empty → список, с crossfade между ними. Общий для
/// главной и страниц approved/pending/recheck. Пока грузится обновление,
/// старый список остаётся на экране; ошибка догрузки — под списком.
class PlantationListStates extends StatelessWidget {
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final String emptyMessage;
  final List<Result> items;
  final ScrollController? controller;
  final bool canLoadNext;
  final bool isFetchingMore;
  final VoidCallback onLoadMore;
  final Widget Function(Result plantation) itemBuilder;

  const PlantationListStates({
    super.key,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onRefresh,
    required this.emptyMessage,
    required this.items,
    required this.canLoadNext,
    required this.isFetchingMore,
    required this.onLoadMore,
    required this.itemBuilder,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final String state;
    final Widget child;
    if (isLoading && items.isEmpty) {
      state = 'loading';
      child = const PlantationSkeletonList();
    } else if (errorMessage != null && items.isEmpty) {
      state = 'error';
      child = FullHeightScroll(
        child: ErrorStateWidget(errorMessage: errorMessage!, onTap: onRetry),
      );
    } else if (items.isEmpty) {
      state = 'empty';
      child = FullHeightScroll(
        child: EmptyStateWidget(
          message: emptyMessage,
          subMessage: "Maʼlumotlarni yangilaş uçun pastga torting",
        ),
      );
    } else {
      state = 'list';
      child = PlantationListOrGridWidget(
        items: items,
        controller: controller,
        canLoadNext: canLoadNext,
        isFetchingMore: isFetchingMore,
        onLoadMore: onLoadMore,
        itemBuilder: itemBuilder,
        loadMoreError: errorMessage,
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: context.colors.accent,
      backgroundColor: context.colors.surfaceVariant,
      child: StateSwitcher(state: state, child: child),
    );
  }
}

/// Список плантаций: один inset-grouped блок на компактной ширине (телефон),
/// сетка карточек (Responsive.getGridColumns) на medium+.
class PlantationListOrGridWidget extends StatefulWidget {
  final List<Result> items;
  final ScrollController? controller;
  final bool canLoadNext;
  final bool isFetchingMore;
  final VoidCallback onLoadMore;
  final Widget Function(Result plantation) itemBuilder;
  final String? loadMoreError;

  const PlantationListOrGridWidget({
    super.key,
    required this.items,
    required this.canLoadNext,
    required this.isFetchingMore,
    required this.onLoadMore,
    required this.itemBuilder,
    this.controller,
    this.loadMoreError,
  });

  @override
  State<PlantationListOrGridWidget> createState() =>
      _PlantationListOrGridWidgetState();
}

class _PlantationListOrGridWidgetState
    extends State<PlantationListOrGridWidget> {
  // Лесенка только для первой пачки строк, а не при прокрутке назад.
  final _shownAt = DateTime.now();
  bool _stagger(int i) =>
      i < 10 &&
      DateTime.now().difference(_shownAt) < const Duration(milliseconds: 600);

  Widget _buildLoadMoreButton() {
    final c = context.colors;
    final labelStyle =
        AppTypography.button(context).copyWith(color: c.onAccent);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          if (widget.loadMoreError != null && !widget.isFetchingMore)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                widget.loadMoreError!,
                textAlign: TextAlign.center,
                style:
                    AppTypography.secondary(context).copyWith(color: c.error),
              ),
            ),
          FilledButton(
            onPressed: widget.isFetchingMore ? null : widget.onLoadMore,
            style: FilledButton.styleFrom(
              backgroundColor: c.accentFill,
              foregroundColor: c.onAccent,
              disabledBackgroundColor: c.accentFill,
              disabledForegroundColor: c.onAccent,
              minimumSize: const Size(0, AppSpacing.minTouchTarget),
              padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.ms, horizontal: AppSpacing.xl),
            ),
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.fast),
              child: widget.isFetchingMore
                  ? Row(
                      key: const ValueKey('more_loading'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: c.onAccent,
                            strokeWidth: 2,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(AppStrings.loading, style: labelStyle),
                      ],
                    )
                  : Text(
                      widget.loadMoreError != null
                          ? AppStrings.buttonTryAgain
                          : "Qolganlarini köriş",
                      key:
                          ValueKey('more_idle_${widget.loadMoreError != null}'),
                      style: labelStyle),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (Responsive.isCompact(context)) {
      return ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: widget.controller,
        padding: listPadding(context),
        itemCount: items.length + (widget.canLoadNext ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == items.length) return _buildLoadMoreButton();
          // Каждая плантация — своя карточка: в одном сплошном блоке строки
          // с несколькими строчками текста сливались.
          return StaggerIn(
            key: ValueKey(items[index].id ?? index),
            index: index,
            enabled: _stagger(index),
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: index == items.length - 1 ? 0 : AppSpacing.sm),
              child: GroupedTile(
                first: true,
                last: true,
                child: widget.itemBuilder(items[index]),
              ),
            ),
          );
        },
      );
    }

    return SingleChildScrollView(
      controller: widget.controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: listPadding(context, top: 16),
      child: Column(
        children: [
          MasonryGridView.count(
            // Иначе safe area из MediaQuery ещё раз сверху и снизу.
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: Responsive.getGridColumns(context),
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            itemCount: items.length,
            itemBuilder: (context, index) => StaggerIn(
              index: index,
              enabled: _stagger(index),
              child: Material(
                color: context.colors.surfaceVariant,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(AppRadii.card),
                child: widget.itemBuilder(items[index]),
              ),
            ),
          ),
          if (widget.canLoadNext) _buildLoadMoreButton(),
        ],
      ),
    );
  }
}
