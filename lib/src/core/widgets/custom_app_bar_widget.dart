import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import '../../../design_system/tokens/typography.dart';
import '../../../localization/app_strings.dart';

/// Сплошной app bar экрана. Стекла здесь нет — оно только на плавающих
/// слоях. Длинный заголовок переносится на вторую строку.
class CustomAppBarWidget extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final bool canPop;
  final List<Widget>? actions;
  final VoidCallback? onBackPressed;

  const CustomAppBarWidget({
    super.key,
    required this.title,
    required this.canPop,
    this.actions,
    this.onBackPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppBar(
      toolbarHeight: kToolbarHeight,
      centerTitle: true,
      backgroundColor: colors.background,
      elevation: 0,
      leading: canPop
          ? IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              color: colors.textPrimary,
              tooltip: AppStrings.buttonBack,
              onPressed: onBackPressed ?? () => context.pop(),
            )
          : null,
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: AppTypography.headlineSmall(context)
            .copyWith(color: colors.textPrimary, height: 1.2),
      ),
      scrolledUnderElevation: 0,
      actions: actions,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
