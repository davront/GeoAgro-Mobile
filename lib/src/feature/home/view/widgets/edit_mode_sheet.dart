import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../detail_page/view/widgets/form_style.dart';

/// Выбор режима правки из списка: «joyida» проверяет GPS при сохранении,
/// поэтому вдали от плантации нужен «masofadan». Возвращает маршрут
/// (editPage / editRemotePage) или null.
Future<String?> showEditModeSheet(BuildContext context) {
  return showFormSheet<String>(
    context,
    (context) => SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader("Tahrirlaş"),
            // Фон шторки — surfaceVariant, карточка — background: контраст.
            Material(
              color: context.colors.background,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: Column(
                children: [
                  EditModeButton(
                    icon: Icons.edit_location_alt_outlined,
                    label: "Tahrirlaş (joyida)",
                    subtitle: "Maydon, tur, rasmlar — joyida turib töldiriladi",
                    onPressed: () =>
                        Navigator.pop(context, AppRouteNames.editPage),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 52),
                    child: Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: context.colors.cardDivider),
                  ),
                  EditModeButton(
                    icon: Icons.edit_note_outlined,
                    label: "Tahrirlaş (masofadan)",
                    subtitle:
                        "Subsidiya, investitsiya va h.k. — istalgan joydan",
                    onPressed: () =>
                        Navigator.pop(context, AppRouteNames.editRemotePage),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Строка режима правки: на странице плантации и в [showEditModeSheet].
class EditModeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback? onPressed;

  const EditModeButton({
    super.key,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(icon,
                  size: 22,
                  color: onPressed == null ? c.textTertiary : c.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.bodyLarge(context).copyWith(
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.caption(context).copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 22, color: c.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
