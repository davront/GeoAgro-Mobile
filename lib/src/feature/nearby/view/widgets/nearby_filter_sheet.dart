import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/components/buttons.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../data/model/fruits/fruit_model.dart';
import '../../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import '../../../tasks/view/widgets/section_ui.dart';
import 'nearby_plantation_card.dart' show nearbyStatusLabel;

/// Возвращает новый фильтр по «Qöllaş», null — закрыли без изменений.
Future<NearbyFilter?> showNearbyFilterSheet(
  BuildContext context, {
  required NearbyFilter initial,
  required List<DistrictOption> districts,
  required List<FruitModel> fruits,
  required bool myDistrictAvailable,
}) {
  return showFormSheet<NearbyFilter>(
    context,
    (_) => _NearbyFilterSheet(
      initial: initial,
      districts: districts,
      fruits: fruits,
      myDistrictAvailable: myDistrictAvailable,
    ),
  );
}

class _NearbyFilterSheet extends StatefulWidget {
  final NearbyFilter initial;
  final List<DistrictOption> districts;
  final List<FruitModel> fruits;

  /// Район пользователя известен — можно «Faqat mening tumanim».
  final bool myDistrictAvailable;

  const _NearbyFilterSheet({
    required this.initial,
    required this.districts,
    required this.fruits,
    required this.myDistrictAvailable,
  });

  @override
  State<_NearbyFilterSheet> createState() => _NearbyFilterSheetState();
}

class _NearbyFilterSheetState extends State<_NearbyFilterSheet> {
  late int? _regionId = widget.initial.regionId;
  late Set<int> _districtIds = {...widget.initial.districtIds};
  late final Set<String> _statuses = {...widget.initial.statuses};
  late Set<int> _fruitIds = {...widget.initial.fruitIds};
  late bool _mine = widget.initial.mine;
  late bool _myDistrict = widget.initial.myDistrict;

  /// Области — из самих районов: отдельного справочника у бэка нет.
  Map<int, String> get _regions {
    final entries = {
      for (final d in widget.districts) d.regionId: d.regionName,
    }.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Map.fromEntries(entries);
  }

  Map<int, String> get _regionDistricts {
    final list = widget.districts.where((d) => d.regionId == _regionId).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return {for (final d in list) d.id: d.name};
  }

  Map<int, String> get _fruits => {for (final f in widget.fruits) f.id: f.name};

  String _summary(Set<int> ids, Map<int, String> names) => switch (ids.length) {
        0 => AppStrings.nearbyAll,
        1 => names[ids.first] ?? AppStrings.nearbySelected(1),
        _ => AppStrings.nearbySelected(ids.length),
      };

  Future<void> _pickRegion() async {
    final picked = await _showPicker<int?>(
      context,
      title: AppStrings.nearbyRegion,
      options: {null: AppStrings.nearbyAll, ..._regions},
      selected: {_regionId},
      multi: false,
    );
    if (picked == null || picked.first == _regionId) return;
    setState(() {
      _regionId = picked.first;
      _districtIds = {};
    });
  }

  Future<void> _pickDistricts() async {
    final picked = await _showPicker<int>(
      context,
      title: AppStrings.nearbyDistrict,
      subtitle: _regions[_regionId],
      options: _regionDistricts,
      selected: _districtIds,
      multi: true,
    );
    if (picked != null) setState(() => _districtIds = picked);
  }

  Future<void> _pickFruits() async {
    final picked = await _showPicker<int>(
      context,
      title: AppStrings.nearbyFruit,
      options: _fruits,
      selected: _fruitIds,
      multi: true,
    );
    if (picked != null) setState(() => _fruitIds = picked);
  }

  void _reset() => setState(() {
        _regionId = null;
        _districtIds = {};
        _statuses.clear();
        _fruitIds = {};
        _mine = false;
        _myDistrict = false;
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final check = Icon(Icons.check_rounded, color: c.accent);
    const gap = SizedBox(height: AppSpacing.lg);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(AppStrings.nearbyFilters),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GroupedSection(
                    color: c.background,
                    header: AppStrings.nearbyStatus,
                    children: [
                      for (final status in NearbyStatus.values)
                        GroupedRow(
                          title: nearbyStatusLabel(status),
                          trailing: _statuses.contains(status) ? check : null,
                          onTap: () => setState(() => _statuses.contains(status)
                              ? _statuses.remove(status)
                              : _statuses.add(status)),
                        ),
                    ],
                  ),
                  // Свой район задан — область и районы выбирать незачем.
                  if (!_myDistrict) ...[
                    gap,
                    GroupedSection(
                      color: c.background,
                      header: AppStrings.nearbyArea,
                      children: [
                        GroupedRow(
                          title: AppStrings.nearbyRegion,
                          value: _regions[_regionId] ?? AppStrings.nearbyAll,
                          chevron: true,
                          onTap: _regions.isEmpty ? null : _pickRegion,
                        ),
                        GroupedRow(
                          title: AppStrings.nearbyDistrict,
                          value: _regionId == null
                              ? AppStrings.nearbyPickRegionFirst
                              : _summary(_districtIds, _regionDistricts),
                          chevron: _regionId != null,
                          onTap: _regionId == null ? null : _pickDistricts,
                        ),
                      ],
                    ),
                  ],
                  if (widget.fruits.isNotEmpty) ...[
                    gap,
                    GroupedSection(
                      color: c.background,
                      children: [
                        GroupedRow(
                          title: AppStrings.nearbyFruit,
                          value: _summary(_fruitIds, _fruits),
                          chevron: true,
                          onTap: _pickFruits,
                        ),
                      ],
                    ),
                  ],
                  gap,
                  GroupedSection(
                    color: c.background,
                    children: [
                      AppSwitchTile(
                        title: AppStrings.nearbyOnlyMine,
                        value: _mine,
                        onChanged: (v) => setState(() => _mine = v),
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.cardPadding),
                      ),
                      if (widget.myDistrictAvailable)
                        AppSwitchTile(
                          title: AppStrings.nearbyOnlyMyDistrict,
                          value: _myDistrict,
                          onChanged: (v) => setState(() => _myDistrict = v),
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.cardPadding),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: AppButtonText(
                      text: AppStrings.nearbyReset,
                      onPressed: _reset,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SheetActions(
            confirmLabel: AppStrings.nearbyApply,
            onCancel: () => Navigator.pop(context),
            onConfirm: () => Navigator.pop(
              context,
              widget.initial.copyWith(
                regionId: () => _regionId,
                districtIds: _districtIds,
                statuses: _statuses,
                fruitIds: _fruitIds,
                mine: _mine,
                myDistrict: _myDistrict,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Список выбора поверх шторки фильтров. Одиночный выбор закрывается по
/// нажатию, множественный — по «Tayyor». null — закрыли без изменений.
Future<Set<T>?> _showPicker<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  required Set<T> selected,
  required bool multi,
  String? subtitle,
}) {
  return showFormSheet<Set<T>>(
    context,
    (context) {
      final current = {...selected};
      return StatefulBuilder(
        builder: (context, setState) {
          final c = context.colors;
          return Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (subtitle == null)
                  SheetHeader(title)
                else
                  // Заголовок с областью: в каком регионе выбираются районы.
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Column(
                      children: [
                        Text(
                          title,
                          style: AppTypography.headlineMedium(context)
                              .copyWith(color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: AppTypography.secondary(context)
                              .copyWith(color: c.textTertiary),
                        ),
                      ],
                    ),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(bottom: multi ? 0 : AppSpacing.md),
                    child: GroupedSection(
                      color: c.background,
                      children: [
                        for (final entry in options.entries)
                          GroupedRow(
                            title: entry.value,
                            trailing: current.contains(entry.key)
                                ? Icon(Icons.check_rounded, color: c.accent)
                                : null,
                            onTap: () {
                              if (!multi) {
                                Navigator.pop(context, {entry.key});
                                return;
                              }
                              setState(() => current.contains(entry.key)
                                  ? current.remove(entry.key)
                                  : current.add(entry.key));
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                if (multi)
                  SheetActions(
                    confirmLabel: AppStrings.nearbyDone,
                    onCancel: () => Navigator.pop(context),
                    onConfirm: () => Navigator.pop(context, current),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}
