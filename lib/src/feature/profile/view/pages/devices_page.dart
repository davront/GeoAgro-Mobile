import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

import '../../../../core/services/fcm_service.dart';
import '../../../../core/storage/app_storage.dart';
import '../../../../core/utils/date_utils.dart' as app_date;
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/load_error_banner.dart';
import '../../../../data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import '../../../tasks/view/widgets/section_ui.dart';

final _devicesVmProvider =
    ChangeNotifierProvider.autoDispose<_DevicesVm>((ref) {
  return _DevicesVm()..load();
});

class _DeviceItem {
  final String token;
  final String? platform;
  final String? appVersion;
  final String? deviceName;
  final String? osVersion;
  final DateTime? createdAt;
  final DateTime? lastUsed;

  _DeviceItem({
    required this.token,
    this.platform,
    this.appVersion,
    this.deviceName,
    this.osVersion,
    this.createdAt,
    this.lastUsed,
  });

  factory _DeviceItem.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic v) {
      if (v == null) return null;
      try {
        return DateTime.tryParse(v.toString());
      } catch (_) {
        return null;
      }
    }

    return _DeviceItem(
      token: (json['device_token'] ?? json['token'] ?? '').toString(),
      platform: json['platform']?.toString(),
      appVersion: json['app_version']?.toString(),
      deviceName: [json['device_name'], json['device_model']]
          .map((v) => v?.toString().trim() ?? '')
          .where((v) => v.isNotEmpty)
          .firstOrNull,
      osVersion: json['os_version']?.toString().trim(),
      createdAt: parse(json['created_at']),
      lastUsed: parse(json['last_used'] ?? json['updated_at']),
    );
  }
}

class _DevicesVm extends ChangeNotifier with LoadErrorSeq {
  final AppRepositoryImpl _repo = AppRepositoryImpl();
  bool isLoading = false;
  String? errorMessage;
  List<_DeviceItem> devices = [];
  String? currentToken;
  final Set<String> _revoking = {};
  // autoDispose: с экрана могут уйти посреди load/revoke.
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool isRevoking(String token) => _revoking.contains(token);

  /// Возвращает текст ошибки: при обновлении уже показанного списка экран
  /// оставляет список и показывает ошибку тостом.
  Future<String?> load() async {
    isLoading = true;
    errorMessage = null;
    _notify();

    try {
      currentToken = FcmService().fcmToken ??
          await AppStorage.$read(key: StorageKey.fcmToken);
    } catch (_) {
      currentToken = null;
    }

    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final raw = await _repo.getDeviceTokens();
      if (raw == null) {
        errorMessage = AppRepositoryImpl.lastErrorMessage ?? "Server bilan boğliq xatolik";
      } else {
        final decoded = jsonDecode(raw);
        final list = decoded is Map<String, dynamic>
            ? (decoded['device_tokens'] ?? decoded['results'] ?? []) as List
            : (decoded as List);
        devices = list
            .whereType<Map<String, dynamic>>()
            .map(_DeviceItem.fromJson)
            .where((d) => d.token.isNotEmpty)
            .toList();
      }
    } catch (e) {
      errorMessage = "Maʼlumotlarni yuklaşda xatolik";
    } finally {
      if (errorMessage != null) errorSeq++;
      isLoading = false;
      _notify();
    }
    return errorMessage;
  }

  Future<bool> revoke(String token) async {
    _revoking.add(token);
    _notify();
    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final res = await _repo.removeDeviceToken(token: token);
      if (res != null) {
        devices.removeWhere((d) => d.token == token);
        return true;
      }
      return false;
    } finally {
      _revoking.remove(token);
      _notify();
    }
  }

  /// Остальные устройства — только когда текущее точно известно, иначе
  /// «все кроме этого» снимет и его.
  List<String> get otherTokens => currentToken == null
      ? const []
      : [
          for (final d in devices)
            if (d.token != currentToken) d.token
        ];

  bool revokingOthers = false;

  /// Массового эндпоинта нет — DELETE по одному, по 5 параллельно.
  /// Возвращает число неудачных.
  Future<int> revokeOthers() async {
    final tokens = otherTokens;
    revokingOthers = true;
    _notify();
    var failed = 0;
    try {
      for (var i = 0; i < tokens.length; i += 5) {
        final batch = tokens.skip(i).take(5);
        final results = await Future.wait(batch.map(revoke));
        failed += results.where((ok) => !ok).length;
      }
    } finally {
      revokingOthers = false;
      _notify();
    }
    return failed;
  }
}

class DevicesPage extends ConsumerWidget {
  const DevicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(_devicesVmProvider);
    // Список уже есть — при обновлении и ошибке остаёмся на нём.
    final state = vm.devices.isNotEmpty
        ? 'list'
        : vm.isLoading
            ? 'loading'
            : 'empty';

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: const CustomAppBarWidget(
        title: "Ulangan qurilmalar",
        canPop: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.getMaxContentWidth(context),
          ),
          // Ошибка при пустом списке — тостом поверх пустого состояния;
          // при списке на экране её показывает onRefresh.
          child: LoadErrorBanner(
            source: vm,
            error: vm.devices.isEmpty ? vm.errorMessage : null,
            child: RefreshIndicator(
              onRefresh: () async {
                final error = await vm.load();
                if (error != null && vm.devices.isNotEmpty && context.mounted) {
                  AppSnackBar.error(context, message: error);
                }
              },
              color: context.colors.accent,
              backgroundColor: context.colors.surfaceVariant,
              child: AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.normal),
                child: KeyedSubtree(
                  key: ValueKey(state),
                  child: _buildBody(context, ref, vm, state),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
      BuildContext context, WidgetRef ref, _DevicesVm vm, String state) {
    Widget fill(Widget child) => LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(height: c.maxHeight, child: Center(child: child)),
          ),
        );
    Widget message(String text) => Padding(
          padding: EdgeInsets.symmetric(horizontal: 32.r),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.bodyLarge(context)
                .copyWith(color: context.colors.textTertiary),
          ),
        );

    if (state == 'loading') {
      return fill(CircularProgressIndicator(color: context.colors.accent));
    }
    if (state == 'empty') {
      // После ошибки «нет устройств» — неправда: причина в тосте.
      return fill(message(vm.errorMessage != null
          ? AppStrings.pullToRefresh
          : "Ulangan qurilmalar yöq"));
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          8.r,
          AppSpacing.screenPadding,
          24.r + MediaQuery.paddingOf(context).bottom),
      children: [
        if (vm.otherTokens.isNotEmpty || vm.revokingOthers) ...[
          GroupedSection(
            children: [
              InkWell(
                onTap: vm.revokingOthers
                    ? null
                    : () => _confirmRevokeOthers(context, ref, vm),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget + 4),
                  child: Center(
                    child: vm.revokingOthers
                        ? SizedBox(
                            width: 20.r,
                            height: 20.r,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: context.colors.destructive),
                          )
                        : Text(
                            "Boşqa qurilmalarni öçiriş "
                            "(${vm.otherTokens.length})",
                            style: AppTypography.bodyLarge(context).copyWith(
                              fontWeight: FontWeight.w500,
                              color: context.colors.destructive,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.md),
        ],
        // A revoked device's row leaves and the block shrinks smoothly.
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.normal),
          curve: AppMotion.easeOut,
          alignment: Alignment.topCenter,
          child: GroupedSection(
            dividerIndent: AppSpacing.cardPadding + 34.r + 14.r,
            children: [
              for (final d in vm.devices)
                _DeviceCard(
                  key: ValueKey(d.token),
                  item: d,
                  isCurrent:
                      vm.currentToken != null && vm.currentToken == d.token,
                  isRevoking: vm.isRevoking(d.token) || vm.revokingOthers,
                  onRevoke: () => _confirmRevoke(context, ref, d),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmRevokeOthers(
      BuildContext context, WidgetRef ref, _DevicesVm vm) async {
    final count = vm.otherTokens.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Boşqa qurilmalarni öçiriş"),
        content: Text("$count ta qurilma röyxatdan olib taşlanadi. "
            "Push-bildirişnomalar faqat şu qurilmaga keladi."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Bekor qiliş"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style:
                TextButton.styleFrom(foregroundColor: ctx.colors.destructive),
            child: const Text("Öçiriş"),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final failed = await ref.read(_devicesVmProvider.notifier).revokeOthers();
    if (!context.mounted) return;
    if (failed == 0) {
      HapticFeedback.lightImpact();
      AppSnackBar.success(context, message: "Boşqa qurilmalar öçirildi");
    } else {
      HapticFeedback.heavyImpact();
      AppSnackBar.error(context,
          message: "$failed ta qurilmani öçirib bölmadi");
    }
  }

  Future<void> _confirmRevoke(
      BuildContext context, WidgetRef ref, _DeviceItem d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Qurilmani öçiriş"),
        content: const Text(
            "Bu qurilmani röyxatdan olib taşlamoqçimisiz? Push-bildirişnomalar bu qurilmaga kelmaydi."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Bekor qiliş"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style:
                TextButton.styleFrom(foregroundColor: ctx.colors.destructive),
            child: const Text("Öçiriş"),
          ),
        ],
      ),
    );
    if (ok == true) {
      final success =
          await ref.read(_devicesVmProvider.notifier).revoke(d.token);
      if (context.mounted) {
        if (success) {
          HapticFeedback.lightImpact();
          AppSnackBar.success(context, message: "Qurilma öçirildi");
        } else {
          HapticFeedback.heavyImpact();
          AppSnackBar.error(context,
              message: AppRepositoryImpl.lastErrorMessage ?? "Xatolik yuz berdi");
        }
      }
    }
  }
}

class _DeviceCard extends StatelessWidget {
  final _DeviceItem item;
  final bool isCurrent;
  final bool isRevoking;
  final VoidCallback onRevoke;

  const _DeviceCard({
    super.key,
    required this.item,
    required this.isCurrent,
    required this.isRevoking,
    required this.onRevoke,
  });

  IconData _icon() {
    switch (item.platform?.toLowerCase()) {
      case 'ios':
        return Icons.phone_iphone;
      case 'android':
        return Icons.phone_android;
      default:
        return Icons.devices_other;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Заголовок — модель, а без неё платформа (не сырое «android»);
    // ниже ОС и версия приложения.
    final platform = switch (item.platform?.trim().toLowerCase()) {
      'android' => 'Android',
      'ios' => 'iOS',
      null || '' => 'Qurilma',
      final p => p[0].toUpperCase() + p.substring(1),
    };
    final version = item.appVersion?.trim() ?? '';
    final title = item.deviceName ?? platform;
    final details = [
      if (item.osVersion?.isNotEmpty ?? false) item.osVersion!,
      if (version.isNotEmpty) 'v$version',
    ].join(' · ');
    final seen = item.lastUsed ?? item.createdAt;
    final lastUsed =
        seen == null ? '' : app_date.DateUtils.formatDateTime(seen.toLocal());

    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.cardPadding, 12.r, 8.r, 12.r),
      child: Row(
        children: [
          SizedBox(
            width: 34.r,
            child: Icon(_icon(), size: 28.r, color: c.accent),
          ),
          SizedBox(width: 14.r),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headlineSmall(context)
                            .copyWith(color: c.textPrimary),
                      ),
                    ),
                    if (isCurrent) ...[
                      SizedBox(width: 8.r),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 8.r, vertical: 2.r),
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: c.fieldFill,
                        ),
                        child: Text(
                          "Joriy",
                          style: AppTypography.labelSmall(context).copyWith(
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (details.isNotEmpty) ...[
                  SizedBox(height: 2.r),
                  Text(
                    details,
                    style: AppTypography.secondary(context)
                        .copyWith(color: c.textSecondary),
                  ),
                ],
                if (lastUsed.isNotEmpty) ...[
                  SizedBox(height: 2.r),
                  Text(
                    "Oxirgi faollik: $lastUsed",
                    style: AppTypography.secondary(context).copyWith(
                      color: c.textTertiary,
                      fontFeatures: tabular,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isCurrent)
            IconButton(
              onPressed: isRevoking ? null : onRevoke,
              icon: AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.fast),
                child: isRevoking
                    ? SizedBox(
                        key: const ValueKey('busy'),
                        width: 18.r,
                        height: 18.r,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.delete_outline_rounded,
                        key: const ValueKey('idle'),
                        color: c.destructive,
                      ),
              ),
              tooltip: "Öçiriş",
            ),
        ],
      ),
    );
  }
}
