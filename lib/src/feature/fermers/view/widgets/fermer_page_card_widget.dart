import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/routes/app_route_names.dart';
import 'package:agro_employee_public/src/data/model/farmer/farmer_list_model.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/src/feature/fermers/view/pages/fermers_page.dart';

import 'farmer_ui.dart';

/// Строка списка фермеров: инициалы, название, INN, адрес; справа —
/// кнопка редактирования.
class FermerPageCardWidget extends ConsumerWidget {
  final FarmerModel fermerModel;
  final VoidCallback onPressed;
  const FermerPageCardWidget(
      {super.key, required this.onPressed, required this.fermerModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final createdBy = fermerModel.createdBy;
    return FarmerPressable(
      // Имя уже в тексте карточки; говорим, что сделает нажатие.
      tapHint: "plantatsiya qöşiş",
      onTap: onPressed,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(16.r, 16.r, 4.r, 16.r),
        decoration: farmerCardDecoration(context),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FarmerAvatar(name: fermerModel.name, size: 44),
            SizedBox(width: 12.r),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fermerModel.name ?? "Nomaʼlum fermer",
                    style: AppTypography.headlineSmall(context)
                        .copyWith(color: c.textPrimary, height: 1.25),
                  ),
                  if (fermerModel.inn != null) ...[
                    SizedBox(height: 3.r),
                    FarmerInnLine(inn: fermerModel.inn.toString()),
                  ],
                  SizedBox(height: 3.r),
                  Text(
                    fermerModel.address?.isNotEmpty == true
                        ? fermerModel.address!
                        : "Manzil maʼlum emas",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.secondary(context)
                        .copyWith(color: c.textSecondary),
                  ),
                  if (createdBy != null) ...[
                    SizedBox(height: 3.r),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: "Yaratgan  ",
                          style: TextStyle(color: c.textTertiary),
                        ),
                        TextSpan(
                          text: farmerCreatorLabel(
                              createdBy.fullName, createdBy.username),
                          style: TextStyle(color: c.textSecondary),
                        ),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption(context),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              onPressed: () => _navigateToEditPage(context, ref),
              tooltip: "Tahrirlaş",
              icon: Icon(
                Icons.edit_outlined,
                size: 22.r,
                color: c.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Идёт проверка доступа — повторный тап по карандашу игнорируем.
  static bool _checkingAccess = false;

  Future<void> _navigateToEditPage(BuildContext context, WidgetRef ref) async {
    final id = fermerModel.id;
    if (id == null || _checkingAccess) return;
    // Доступ решает бэк: фермера чужого района поиск по ИНН находит, но
    // GET отдаёт 403/404 — тогда форму не открываем, а говорим почему.
    _checkingAccess = true;
    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final data = await AppRepositoryImpl().getFarmerById(id);
      if (!context.mounted) return;
      if (data == null && AppRepositoryImpl.lastFarmerNoAccess) {
        _showNoAccessDialog(context,
            AppRepositoryImpl.lastErrorMessage ?? AppStrings.farmerEditNoAccess);
        return;
      }
    } finally {
      _checkingAccess = false;
    }
    // Остальные ошибки (сеть и т.п.) страница правки покажет сама.
    final result = await context.push<bool?>(
      "/${AppRouteNames.farmers}/${AppRouteNames.editFarmer}",
      extra: fermerModel.id,
    );
    if (result == true) {
      await ref.read(fermerPageVM).getFermers(isLoadMore: false);
    }
  }

  void _showNoAccessDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.lock_outline_rounded, size: 48),
        iconColor: context.colors.destructive,
        title: const Text("Ruxsat yöq"),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Tuşunarli"),
          ),
        ],
      ),
    );
  }
}
