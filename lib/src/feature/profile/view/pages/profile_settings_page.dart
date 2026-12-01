import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/buttons.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/colors.dart'
    as design_colors;
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/routes/app_route_names.dart';
import 'package:agro_employee_public/src/core/widgets/custom_app_bar_widget.dart';
import 'package:agro_employee_public/src/core/tools/uzbek_phone_formatter.dart';
import 'package:agro_employee_public/src/core/services/permissions_service.dart';
import 'package:agro_employee_public/src/data/model/user/user_info_model.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/src/core/widgets/app_material_context.dart'
    show themeProvider;
import 'package:agro_employee_public/src/feature/home/view/widgets/home_drower.dart'
    show confirmAndLogout, userInitials;
import 'package:agro_employee_public/src/feature/home/view/widgets/support_bot.dart';
import 'package:agro_employee_public/src/feature/tasks/view/widgets/section_ui.dart';

class ProfileSettingsPage extends ConsumerStatefulWidget {
  const ProfileSettingsPage({super.key});

  @override
  ConsumerState<ProfileSettingsPage> createState() =>
      _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends ConsumerState<ProfileSettingsPage>
    with WidgetsBindingObserver {
  UserInfoModel? _userInfo;
  bool _isLoading = true;

  bool _locationPermission = false;
  bool _notificationPermission = false;
  bool _isLoadingPermissions = true;

  final _permissionsService = PermissionsService();
  final _repository = AppRepositoryImpl();

  static const Map<int, String> _regionNames = {
    1: 'Toşkent',
    2: 'Andijon',
    3: 'Buxoro',
    4: 'Farğona',
    5: 'Jizzax',
    6: 'Qaşqadaryo',
    7: 'Navoiy',
    8: 'Namangan',
    9: 'Samarqand',
    10: 'Sirdaryo',
    11: 'Surxondaryo',
    12: 'Qoraqalpoğiston',
    13: 'Xorazm',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserInfo();
    _loadPermissionsStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Вернулись из системных настроек — разрешение могло измениться.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadPermissionsStatus();
  }

  Future<void> _loadPermissionsStatus() async {
    final statuses = await _permissionsService.getAllPermissionsStatus();
    if (!mounted) return;
    setState(() {
      _locationPermission = statuses['location'] ?? false;
      _notificationPermission = statuses['notifications'] ?? false;
      _isLoadingPermissions = false;
    });
  }

  Future<void> _loadUserInfo() async {
    UserInfoModel? info;
    try {
      final response = await _repository.getUserInfo(forceRefresh: true);
      final decoded = response == null ? null : jsonDecode(response);
      if (decoded is Map<String, dynamic>) {
        info = UserInfoModel.fromJson(decoded);
      }
    } catch (_) {}
    if (!mounted) return;
    // Обновление не удалось, а профиль уже на экране — оставляем его.
    if (info == null && _userInfo != null) {
      setState(() => _isLoading = false);
      AppSnackBar.error(context, message: AppStrings.profileLoadFailed);
      return;
    }
    setState(() {
      _userInfo = info;
      _isLoading = false;
    });
  }

  void _retryUserInfo() {
    setState(() => _isLoading = true);
    _loadUserInfo();
  }

  /// После повторного отказа Android диалог больше не показывает —
  /// разрешение включается только в настройках, туда и ведём.
  Future<void> _requestPermission({
    required Future<bool> Function() requestFn,
    required String permissionName,
  }) async {
    final granted = await requestFn();
    if (!mounted) return;
    if (granted) {
      HapticFeedback.lightImpact();
    } else {
      AppSnackBar.error(
        context,
        message: "$permissionName: ${AppStrings.permissionDenied}",
        actionLabel: AppStrings.permissionOpenSettings,
        onAction: _permissionsService.openAppSettings,
      );
    }
    await _loadPermissionsStatus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: CustomAppBarWidget(
        title: "Profil",
        canPop: false,
        actions: [
          TextButton(
            onPressed: () => confirmAndLogout(context),
            style: TextButton.styleFrom(foregroundColor: colors.destructive),
            child: const Text(AppStrings.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadUserInfo,
        color: colors.accent,
        backgroundColor: colors.surfaceVariant,
        child: AnimatedSwitcher(
          duration: AppMotion.of(context, AppMotion.normal),
          child: _isLoading
              ? LayoutBuilder(
                  key: const ValueKey('loading'),
                  builder: (context, constraints) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                      height: constraints.maxHeight,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: colors.accent,
                        ),
                      ),
                    ),
                  ),
                )
              : KeyedSubtree(
                  key: const ValueKey('content'),
                  child: _buildContent(),
                ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final compact = Responsive.isCompact(context);
    final gap = SizedBox(height: 24.r, width: 16.r);

    // Профиль не загрузился — блок не строим: строки читают _userInfo!.
    final personal = _userInfo == null
        ? null
        : GroupedSection(
            header: "Şaxsiy maʼlumotlar",
            dividerIndent: GroupedRow.iconIndent,
            children: _personalInfoRows(),
          );
    final theme = GroupedSection(
      header: "Mavzu",
      children: [_buildThemeControl()],
    );
    final permissions = _buildPermissionsSection();
    final devices = GroupedSection(
      header: "Qurilmalar",
      children: [
        GroupedRow(
          icon: Icons.devices_other_outlined,
          title: "Ulangan qurilmalar",
          subtitle: "Akkauntga kirgan qurilmalarni köriş va öçiriş",
          chevron: true,
          // Маршрут вложен в farmers (router_config.dart).
          onTap: () => context
              .push('/${AppRouteNames.farmers}/${AppRouteNames.devices}'),
        ),
      ],
    );
    final support = GroupedSection(
      header: "Qöllab-quvvatlaş",
      children: [
        GroupedRow(
          icon: Icons.support_agent_outlined,
          title: "Telegram bot",
          subtitle: "Taklif va şikoyatlar uçun @geoagro_bot",
          trailing: Icon(
            Icons.north_east_rounded,
            size: 18,
            color: context.colors.textTertiary,
            semanticLabel: "Telegramda oçiladi",
          ),
          onTap: () => openSupportBot(context),
        ),
      ],
    );

    Widget pair(Widget a, Widget b) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: a), gap, Expanded(child: b)],
        );

    final blocks = <Widget>[
      _buildProfileHeader(),
      if (compact) ...[
        if (personal != null) personal,
        theme,
        permissions,
        devices,
        support,
      ] else ...[
        if (personal != null) pair(personal, theme) else theme,
        pair(
          permissions,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [devices, gap, support],
          ),
        ),
      ],
    ];

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: Responsive.getMaxContentWidth(context),
        ),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            8.r,
            AppSpacing.screenPadding,
            24.r + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < blocks.length; i++) ...[
                if (i > 0) gap,
                StaggeredEntrance(index: i, child: blocks[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // THEME
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Widget _buildThemeControl() {
    final themeNotifier = ref.watch(themeProvider);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 12.r),
      child: AppSegmentedControl<ThemeMode>(
        segments: const {
          ThemeMode.light: "Kunduzgi",
          ThemeMode.dark: "Tungi",
          ThemeMode.system: "Tizim",
        },
        selected: themeNotifier.themeMode,
        onChanged: (mode) =>
            ref.read(themeProvider.notifier).setThemeMode(mode),
      ),
    );
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // PROFILE HEADER
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Widget _buildProfileHeader() {
    final colors = context.colors;
    final user = _userInfo;
    if (user == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 24.r, horizontal: 16.r),
        child: Column(
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 48.r, color: colors.textTertiary),
            SizedBox(height: 12.r),
            Text(
              AppStrings.profileLoadFailed,
              textAlign: TextAlign.center,
              style: AppTypography.headlineSmall(context)
                  .copyWith(color: colors.textPrimary),
            ),
            SizedBox(height: 4.r),
            Text(
              AppStrings.networkError,
              textAlign: TextAlign.center,
              style: AppTypography.secondary(context)
                  .copyWith(color: colors.textTertiary),
            ),
            SizedBox(height: 8.r),
            AppButtonText(
              text: AppStrings.buttonTryAgain,
              icon: Icons.refresh_rounded,
              onPressed: _retryUserInfo,
            ),
          ],
        ),
      );
    }

    final avatar = 88.r;
    return Padding(
      padding: EdgeInsets.only(top: 8.r),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Container(
              width: avatar,
              height: avatar,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    design_colors.AppColors.accentGreen,
                    design_colors.AppColors.accentGreenDark,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Text(
                userInitials(user.displayName),
                style: AppTypography.headline2(context)
                    .copyWith(color: Colors.white),
              ),
            ),
          ),
          SizedBox(height: 12.r),
          Text(
            user.displayName.isNotEmpty ? user.displayName : user.username,
            textAlign: TextAlign.center,
            style: AppTypography.title(context)
                .copyWith(color: colors.textPrimary),
          ),
          // Район и телефон — в «Şaxsiy maʼlumotlar» ниже, без дублей.
        ],
      ),
    );
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // PERSONAL INFO
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// Только при загруженном профиле: без него строк не показываем.
  List<Widget> _personalInfoRows() {
    final user = _userInfo!;
    String orDash(String v) => v.trim().isEmpty ? "Körsatilmagan" : v;
    return [
      GroupedRow(
          icon: Icons.person_outline,
          title: "F.I.Ş.",
          value: orDash(user.displayName)),
      GroupedRow(
          icon: Icons.place_outlined,
          title: "Viloyat",
          value: _regionNames[user.regionId] ?? "Körsatilmagan"),
      GroupedRow(
          icon: Icons.map_outlined,
          title: "Tuman",
          value: orDash(user.districtName)),
      GroupedRow(
          icon: Icons.phone_outlined,
          title: "Telefon",
          value: orDash(UzbekPhoneFormatter.display(user.phoneNumber)),
          valueNoWrap: true),
    ];
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // PERMISSIONS
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Widget _buildPermissionsSection() {
    return GroupedSection(
      header: "Ruxsatlar",
      dividerIndent: GroupedRow.iconIndent,
      children: [
        // Камеру и галерею запрашивает image_picker в момент съёмки,
        // статус отсюда не узнать — ведём в системные настройки.
        GroupedRow(
          icon: Icons.photo_camera_outlined,
          title: AppStrings.permissionMediaTitle,
          subtitle: AppStrings.permissionMediaSubtitle,
          chevron: true,
          onTap: _permissionsService.openAppSettings,
        ),
        _buildPermissionRow(
          icon: Icons.location_on_outlined,
          title: "Geolokatsiya",
          isEnabled: _locationPermission,
          onTap: () => _requestPermission(
            requestFn: _permissionsService.requestLocationPermission,
            permissionName: "Geolokatsiya",
          ),
        ),
        _buildPermissionRow(
          icon: Icons.notifications_outlined,
          title: "Bildirişnomalar",
          isEnabled: _notificationPermission,
          onTap: () => _requestPermission(
            requestFn: _permissionsService.requestNotificationPermission,
            permissionName: "Bildirişnomalar",
          ),
        ),
      ],
    );
  }

  Widget _buildPermissionRow({
    required IconData icon,
    required String title,
    required bool isEnabled,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    final size = 24.r;
    final Widget status;
    if (_isLoadingPermissions) {
      status = SizedBox(
        key: const ValueKey('loading'),
        width: size,
        height: size,
        child: Padding(
          padding: EdgeInsets.all(2.r),
          child:
              CircularProgressIndicator(strokeWidth: 2, color: colors.accent),
        ),
      );
    } else {
      status = Icon(
        isEnabled ? Icons.check_circle_rounded : Icons.circle_outlined,
        key: ValueKey(isEnabled),
        color: isEnabled ? colors.accent : colors.controlBorder,
        size: size,
        semanticLabel: isEnabled ? "Ruxsat berilgan" : "Ruxsat berilmagan",
      );
    }
    return GroupedRow(
      icon: icon,
      title: title,
      trailing: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fast),
        child: status,
      ),
      onTap: isEnabled || _isLoadingPermissions ? null : onTap,
    );
  }
}
