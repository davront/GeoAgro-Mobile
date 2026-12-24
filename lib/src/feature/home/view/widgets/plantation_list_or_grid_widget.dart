import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/load_error_banner.dart';
import '../../../../data/model/plantation/plantations_list_model.dart';
import 'home_ui.dart';

/// Пустой результат поиска.
const searchEmptyMessage = "Qidiruv böyiça heç narsa topilmadi";

/// loading → empty → список, с crossfade между ними. Общий для
/// главной и страниц approved/pending/recheck. Пока грузится обновление,
/// старый список остаётся на экране; ошибка догрузки — под списком.
/// Ошибка первой страницы — тостом поверх пустого состояния, повтор —
/// pull-to-refresh.
class PlantationListStates extends StatelessWidget {
  final bool isLoading;
  final String? errorMessage;
  final LoadErrorSeq errors;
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
    required this.errors,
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
    } else if (items.isEmpty) {
      state = 'empty';
      child = FullHeightScroll(
        // После ошибки «пока нет» — неправда: причина в тосте, здесь — как повторить.
        child: errorMessage != null
            ? const EmptyStateWidget(message: AppStrings.pullToRefresh)
            : EmptyStateWidget(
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
    return LoadErrorBanner(
      source: errors,
      // С непустым списком ошибка — догрузки, её показывает строка под ним.
      error: items.isEmpty ? errorMessage : null,
      child: RefreshIndicator(
        onRefresh: onRefresh,
        color: context.colors.accent,
        backgroundColor: context.colors.surfaceVariant,
        child: StateSwitcher(state: state, child: child),
      ),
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

  /// Следующая страница грузится сама, когда до конца меньше ~экрана —
  /// как в списках фермера и «рядом». После ошибки — только по кнопке,
  /// иначе каждый скролл повторял бы упавший запрос.
  // ponytail: страница (20) должна быть выше экрана; иначе прокрутки нет и
  // догрузка не начнётся — тогда грузить и по ScrollMetricsNotification.
  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 &&
        n.metrics.extentAfter < 600 &&
        widget.canLoadNext &&
        !widget.isFetchingMore &&
        widget.loadMoreError == null) {
      widget.onLoadMore();
    }
    return false;
  }

  Widget _buildLoadMoreFooter() {
    final c = context.colors;
    final error = widget.loadMoreError;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: error == null || widget.isFetchingMore
          ? Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: c.accent,
                  strokeWidth: 2,
                  semanticsLabel: AppStrings.loading,
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    error,
                    textAlign: TextAlign.center,
                    style: AppTypography.secondary(context)
                        .copyWith(color: c.error),
                  ),
                ),
                FilledButton(
                  onPressed: widget.onLoadMore,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accentFill,
                    foregroundColor: c.onAccent,
                    minimumSize: const Size(0, AppSpacing.minTouchTarget),
                    padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.ms, horizontal: AppSpacing.xl),
                  ),
                  child: Text(AppStrings.buttonTryAgain,
                      style: AppTypography.button(context)
                          .copyWith(color: c.onAccent)),
                ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Responsive.isCompact(context) ? _list(items) : _grid(items),
    );
  }

  Widget _list(List<Result> items) => ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        controller: widget.controller,
        padding: listPadding(context),
        itemCount: items.length + (widget.canLoadNext ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == items.length) return _buildLoadMoreFooter();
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

  Widget _grid(List<Result> items) => SingleChildScrollView(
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
            if (widget.canLoadNext) _buildLoadMoreFooter(),
          ],
        ),
      );
}
