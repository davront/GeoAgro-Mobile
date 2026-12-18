import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';

/// Вкладки списков на «Uy»: сегменты сверху, свайп между вкладками.
/// Вкладка не пересоздаётся при уходе на соседнюю — список, поиск и
/// прокрутка остаются, повторного запроса нет.
class HomeStatusTabs extends StatefulWidget {
  final List<(String, Widget)> tabs;

  const HomeStatusTabs({super.key, required this.tabs});

  @override
  State<HomeStatusTabs> createState() => _HomeStatusTabsState();
}

class _HomeStatusTabsState extends State<HomeStatusTabs>
    with SingleTickerProviderStateMixin {
  late final _controller =
      TabController(length: widget.tabs.length, vsync: this);
  var _selected = 0;

  @override
  void initState() {
    super.initState();
    // Бегунок сегментов переезжает на середине свайпа, а не после него.
    _controller.animation!.addListener(() {
      final i = _controller.animation!.value.round();
      if (i != _selected) setState(() => _selected = i);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppSegmentedControl<int>(
            segments: {
              for (var i = 0; i < widget.tabs.length; i++) i: widget.tabs[i].$1
            },
            selected: _selected,
            onChanged: _controller.animateTo,
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _controller,
            children: [for (final t in widget.tabs) _KeepAlive(child: t.$2)],
          ),
        ),
      ],
    );
  }
}

class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
