import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../vm/login_vm.dart';
import '../../../../core/tools/assets.dart';
import '../../../../core/widgets/main_button.dart';
import '../../../home/view/pages/home_page.dart' show homePageVM;
import '../../../fermers/view/pages/fermers_page.dart' show fermerPageVM;
import '../../../home/view/pages/natification_page.dart' show notificationsVM;
import '../../../tasks/view/pages/tasks_page.dart' show tasksVM;
import '../widgets/modern_login_input_widget.dart';
import '../../../home/view/widgets/support_bot.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../core/queue/upload_queue_provider.dart';
import '../../../../core/setting/setup.dart' as app_setup;

// autoDispose: после выхода поля не хранят логин и пароль прошлого входа.
final loginPageVM = ChangeNotifierProvider.autoDispose<LoginVm>((ref) {
  return LoginVm();
});

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  // Встряска блока полей при ошибке валидации.
  late final AnimationController _shakeController = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late FocusNode _usernameFocus;
  late FocusNode _passwordFocus;

  @override
  void initState() {
    super.initState();
    _usernameFocus = FocusNode();
    _passwordFocus = FocusNode();

    _fadeController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: AppMotion.easeOut,
    );

    _slideController = AnimationController(
      vsync: this,
      duration: AppMotion.page,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: AppMotion.easeOut,
    ));

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _fadeController.value = 1;
      _slideController.value = 1;
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    LoginVm vm = ref.watch(loginPageVM);
    final loginVmNotifier = ref.read(loginPageVM.notifier);

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: Stack(
          children: [
            FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.screenPadding,
                          vertical: AppSpacing.xxl,
                        ),
                        child: Form(
                          key: vm.formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(height: 20.h),
                              _buildLogoSection(),
                              SizedBox(height: 40.h),
                              _buildTitleSection(),
                              SizedBox(height: 32.h),
                              _buildFormFields(vm, loginVmNotifier),
                              SizedBox(height: 32.h),
                              _buildLoginButton(vm, loginVmNotifier),
                              SizedBox(height: 24.h),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _buildHelpButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoSection() {
    return Column(
      children: [
        Image.asset(
          Assets.gerbImg,
          semanticLabel: "Özbekiston gerbi",
          height: 104.h,
          fit: BoxFit.contain,
        ),
        SizedBox(height: 20.h),
        Text(
          "Qişloq xöjaligi vazirligi\nhuzuridagi",
          textAlign: TextAlign.center,
          style: AppTypography.secondary(context)
              .copyWith(color: context.colors.textTertiary),
        ),
        SizedBox(height: 4.h),
        Text(
          "Agrosanoatni rivojlantiriş agentligi",
          textAlign: TextAlign.center,
          style: AppTypography.headlineSmall(context)
              .copyWith(color: context.colors.textPrimary),
        ),
      ],
    );
  }

  Widget _buildTitleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(
            "Tizimga kiriş",
            textAlign: TextAlign.center,
            style: AppTypography.headline2(context)
                .copyWith(color: context.colors.textPrimary),
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          "Davom etiş uçun foydalanuvçi nomi va parolni kiriting",
          textAlign: TextAlign.center,
          style: AppTypography.bodyLarge(context)
              .copyWith(color: context.colors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildFormFields(LoginVm vm, LoginVm loginVmNotifier) {
    final c = context.colors;
    // ≈6 dp, 3 полных качания, затухая.
    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        final t = _shakeController.value;
        return Transform.translate(
          offset: Offset(math.sin(t * math.pi * 6) * 6 * (1 - t), 0),
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: c.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          duration: AppMotion.of(context, AppMotion.normal),
          curve: AppMotion.easeOut,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ModernLoginInputWidget(
                  label: "Foydalanuvçi nomi",
                  icon: Icons.person_outline_rounded,
                  autofillHints: const [AutofillHints.username],
                  controller: vm.userNameC,
                  focusNode: _usernameFocus,
                  textInputAction: TextInputAction.next,
                  onSubmitted: () {
                    _usernameFocus.unfocus();
                    FocusScope.of(context).requestFocus(_passwordFocus);
                  },
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return "Foydalanuvçi nomini kiriting";
                    }
                    return null;
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 56),
                  child: Divider(
                      height: 0.5, thickness: 0.5, color: c.cardDivider),
                ),
                ModernLoginInputWidget(
                  label: "Parol",
                  icon: Icons.lock_outline_rounded,
                  autofillHints: const [AutofillHints.password],
                  controller: vm.passwordC,
                  focusNode: _passwordFocus,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: () {
                    _passwordFocus.unfocus();
                    _handleLogin(vm, loginVmNotifier);
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Parolni kiriting";
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Единая точка входа для сабмита логина — вызывается и с Enter на
  /// клавиатуре, и с кнопки "Kirish".
  Future<void> _handleLogin(LoginVm vm, LoginVm loginVmNotifier) async {
    if (vm.isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!vm.formKey.currentState!.validate()) {
      // Ошибки уже под полями; тост не дублируем.
      HapticFeedback.heavyImpact();
      if (!MediaQuery.of(context).disableAnimations) {
        _shakeController.forward(from: 0);
      }
      return;
    }
    final isSuccess = await loginVmNotifier.login();
    if (!mounted) return;
    if (isSuccess) {
      HapticFeedback.lightImpact();
      // Предложить сохранить логин/пароль в менеджере паролей.
      TextInput.finishAutofillContext();
      // Данные прошлого пользователя не должны пережить новый вход.
      ref.invalidate(homePageVM);
      ref.invalidate(fermerPageVM);
      ref.invalidate(notificationsVM);
      ref.invalidate(tasksVM);
      // Офлайн-очередь пережила форс-логаут: чужие записи не отправляем.
      if (app_setup.userId != 0) {
        await ref
            .read(uploadQueueServiceProvider)
            .dropOtherUsers(app_setup.userId);
        if (!mounted) return;
      }
      context.go(AppRouteNames.home);
    } else {
      AppSnackBar.error(
        context,
        message: vm.errorMessage ?? "Xatolik yuz berdi",
      );
    }
  }

  Widget _buildLoginButton(LoginVm vm, LoginVm loginVmNotifier) {
    return MainButton(
      text: "Kiriş",
      isLoading: vm.isLoading,
      onTap: () => _handleLogin(vm, loginVmNotifier),
    );
  }

  Widget _buildHelpButton() {
    return Positioned(
      top: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: IconButton(
            tooltip: "Qöllab-quvvatlaş",
            onPressed: () => openSupportBot(context),
            style: IconButton.styleFrom(
              backgroundColor: context.colors.surfaceVariant,
              minimumSize: const Size.square(AppSpacing.minTouchTarget),
            ),
            icon: Icon(
              Icons.question_mark_rounded,
              size: 22,
              color: context.colors.accent,
            ),
          ),
        ),
      ),
    );
  }
}
