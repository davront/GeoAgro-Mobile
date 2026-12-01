import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/buttons.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/setting/interited_remote_notifair.dart';
import 'package:agro_employee_public/src/core/utils/network_utils.dart';
import 'package:agro_employee_public/src/core/widgets/main_button.dart';
import 'package:agro_employee_public/src/feature/home/view/widgets/support_bot.dart';

class BlockedPage extends StatefulWidget {
  const BlockedPage({super.key});

  @override
  State<BlockedPage> createState() => _BlockedPageState();
}

class _BlockedPageState extends State<BlockedPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: AppMotion.normal);
  bool _checking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Блокировка приходит из Remote Config: снятая — роутер сам уведёт с экрана.
  Future<void> _recheck() async {
    final remote = InheritedRemoteNotifier.maybeOf(context);
    if (remote == null || _checking) return;
    setState(() => _checking = true);
    // Без сети проверять нечего — сразу говорим об этом.
    if (!await NetworkUtils.hasInternetConnection()) {
      if (!mounted) return;
      setState(() => _checking = false);
      AppSnackBar.error(context, message: AppStrings.networkError);
      return;
    }
    final fetched = await remote.fetchAndActivate();
    if (!mounted) return;
    setState(() => _checking = false);
    // Ошибка запроса блокировку не снимает — говорим, что нет связи.
    if (!fetched) {
      AppSnackBar.error(context, message: AppStrings.networkError);
    } else if (remote.isBlocked) {
      AppSnackBar.info(context, message: AppStrings.blockedStill);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fade = CurvedAnimation(parent: _c, curve: AppMotion.easeOut);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: AnimatedBuilder(
              animation: fade,
              builder: (_, child) => Opacity(
                opacity: fade.value,
                child: Transform.translate(
                  offset: Offset(0, 8 * (1 - fade.value)),
                  child: child,
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: c.error.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.lock_rounded, size: 44, color: c.error),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      AppStrings.blockedTitle,
                      textAlign: TextAlign.center,
                      style: AppTypography.headline3(context)
                          .copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      AppStrings.blockedMessage,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyLarge(context)
                          .copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    MainButton(
                      text: AppStrings.blockedContactBot,
                      onTap: () => openSupportBot(context),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButtonText(
                      text: AppStrings.blockedRecheck,
                      isLoading: _checking,
                      onPressed: _recheck,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
