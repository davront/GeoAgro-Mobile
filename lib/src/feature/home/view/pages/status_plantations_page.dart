import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/search_bar_widget.dart';
import '../../vm/status_plantations_vm.dart';
import '../widgets/home_page_card_widget.dart';
import '../widgets/plantation_list_or_grid_widget.dart';

/// Страница списка плантаций одного статуса (ссылки с виджета на
/// домашнем экране телефона).
class StatusPlantationsPage extends StatelessWidget {
  final String title;
  final String emptyMessage;
  final ChangeNotifierProvider<StatusPlantationsVm> provider;

  const StatusPlantationsPage({
    super.key,
    required this.title,
    required this.emptyMessage,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: CustomAppBarWidget(title: title, canPop: true),
      body:
          StatusPlantationsList(emptyMessage: emptyMessage, provider: provider),
    );
  }
}

/// Поиск и список плантаций одного статуса: тело страницы статуса и
/// вкладка на «Uy».
class StatusPlantationsList extends ConsumerStatefulWidget {
  final String emptyMessage;
  final ChangeNotifierProvider<StatusPlantationsVm> provider;

  const StatusPlantationsList({
    super.key,
    required this.emptyMessage,
    required this.provider,
  });

  @override
  ConsumerState<StatusPlantationsList> createState() =>
      _StatusPlantationsListState();
}

class _StatusPlantationsListState extends ConsumerState<StatusPlantationsList> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(widget.provider);
    return Column(
      children: [
        SearchBarWidget(onSearchChanged: vm.search),
        Expanded(
          child: PlantationListStates(
            isLoading: vm.isLoading,
            errorMessage: vm.errorMessage,
            onRetry: () => vm.fetch(),
            onRefresh: () async {
              await vm.fetch();
              final error = vm.refreshError;
              if (error != null && context.mounted) {
                AppSnackBar.error(context, message: error);
              }
            },
            emptyMessage: vm.searchQuery != null
                ? searchEmptyMessage
                : widget.emptyMessage,
            items: vm.list,
            controller: _controller,
            canLoadNext: vm.canLoadNext,
            isFetchingMore: vm.isFetchingMore,
            onLoadMore: () => vm.fetch(isLoadMore: true),
            itemBuilder: (plantation) => HomePageCardWidget(
              plantation: plantation,
              showEditButton: true,
              onChanged: () => vm.fetch(),
            ),
          ),
        ),
      ],
    );
  }
}
