import 'dart:convert';

import '../../../google_map/sub_area_polygons.dart';
import 'package:agro_employee_public/design_system/tokens/colors.dart'
    as design_colors;
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../data/model/plantation/edit_plantation.dart';
import '../../../../data/model/plantation/comment_model.dart';
import '../../../../data/repository/app_repository_impl.dart';
import '../../../../core/utils/plantation_status.dart';
import 'package:agro_employee_public/src/feature/google_map/vm/plantation_map_view_vm.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/utils/date_utils.dart' show plantedDateLabel;
import '../pages/home_page.dart';
import '../widgets/delete_confirmation_dialog.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import 'package:agro_employee_public/design_system/components/glass.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../widgets/edit_mode_sheet.dart';
import '../../../../core/utils/check_before_open.dart';

final plantationViewVM = ChangeNotifierProvider.autoDispose
    .family<_PlantationViewVm, int>((ref, id) {
  return _PlantationViewVm(id);
});

// dispose зовёт сам ChangeNotifierProvider — ref.onDispose дал бы второй.
final plantationMapMiniVM = ChangeNotifierProvider.autoDispose
    .family<PlantationMapViewVm, int>(
        (ref, id) => PlantationMapViewVm(id, loadBoundaries: false));

// Только иконки статус-бара: навбар не трогаем.
const _lightStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);
const _darkStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
);

/// Локальный класс секции (замена DetailSection из screen_shells)
class _DetailSection {
  final String title;
  final IconData? icon;
  final Widget content;

  _DetailSection({
    required this.title,
    this.icon,
    required this.content,
  });
}

class _PlantationViewVm extends ChangeNotifier {
  final AppRepositoryImpl _repo = AppRepositoryImpl();
  final int plantationId;

  bool isLoading = true;
  String? errorMessage;
  EditPlantationModel? plantation;

  /// Сырой ответ детали — из него сразу рисуется контур на мини-карте.
  Map<String, dynamic>? rawJson;

  /// Имена пользователей: создатель и модератор
  String? createdByName;
  String? moderatedByName;

  _PlantationViewVm(this.plantationId) {
    _loadPlantation();
  }

  Future<void> _loadPlantation() async {
    try {
      isLoading = true;
      errorMessage = null;
      notifyListeners();

      AppRepositoryImpl.lastErrorMessage = null;
      final data = await _repo.getPlantationDetail(id: plantationId);
      if (data == null) {
        errorMessage = AppRepositoryImpl.lastErrorMessage ??
            "Maʼlumotlarni yuklab bölmadi. Internetni tekşirib, qayta urinib köring";
      } else {
        plantation = editPlantationModelFromJson(data);
        rawJson = jsonDecode(data) as Map<String, dynamic>;
        // Загружаем имена пользователей асинхронно
        _loadUserNames();
      }
    } catch (e) {
      debugPrint('Plantation detail load error: $e');
      errorMessage = "Maʼlumotlarni qayta işlaşda xatolik yuz berdi";
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Асинхронно загружает имена пользователей (создатель и модератор)
  Future<void> _loadUserNames() async {
    final createdById = plantation?.createdBy;
    final moderatedById = plantation?.moderatedBy;

    // Загружаем параллельно
    final futures = <Future>[];

    if (createdById != null) {
      futures.add(_fetchUserName(createdById).then((name) {
        createdByName = name;
      }));
    }

    if (moderatedById != null) {
      futures.add(_fetchUserName(moderatedById).then((name) {
        moderatedByName = name;
      }));
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
      notifyListeners();
    }
  }

  /// Получает имя пользователя по ID через API
  Future<String?> _fetchUserName(int userId) async {
    try {
      final data = await _repo.getUserById(id: userId);
      if (data != null) {
        final json = jsonDecode(data) as Map<String, dynamic>;
        // Пробуем разные возможные поля для имени
        final fullName =
            json['full_name'] ?? json['display_name'] ?? json['name'];
        final firstName = json['first_name']?.toString() ?? '';
        final lastName = json['last_name']?.toString() ?? '';

        if (fullName != null && fullName.toString().trim().isNotEmpty) {
          return fullName.toString();
        }
        if (firstName.isNotEmpty || lastName.isNotEmpty) {
          return '$firstName $lastName'.trim();
        }
        // Если имени нет, пробуем username
        final username = json['username'];
        if (username != null) return username.toString();
      }
    } catch (e) {
      debugPrint('Failed to fetch user name for id=$userId: $e');
    }
    return null;
  }

  void retry() => _loadPlantation();

  // Загрузка может закончиться после ухода со страницы.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }
}

class PlantationViewPage extends ConsumerStatefulWidget {
  final int id;
  const PlantationViewPage({super.key, required this.id});

  @override
  ConsumerState<PlantationViewPage> createState() => _PlantationViewPageState();
}

class _PlantationViewPageState extends ConsumerState<PlantationViewPage> {
  bool _hasTriedToInitializeFromDetail = false;

  /// Карта-шапка ушла под статус-бар — показываем компактный app bar.
  final _collapsed = ValueNotifier(false);

  @override
  void dispose() {
    _collapsed.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Деталь грузит сам VM при создании; здесь — только соседи для карты.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(plantationMapMiniVM(widget.id)).loadRelatedPlantations();
    });
  }

  /// Ключевые цифры: 2 колонки, подпись 13 sp над значением 22 sp.
  Widget _buildFigures(BuildContext context, List<_InfoEntry> entries) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final rows = <Widget>[];
    for (var i = 0; i < entries.length; i += 2) {
      if (i > 0) {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 0.5, thickness: 0.5, color: c.cardDivider),
        ));
      }
      final pair = entries.skip(i).take(2).toList();
      // Подпись одной ячейки может перенестись (ts 1,3) — значения в паре
      // всё равно стоят на одной линии, по нижнему краю.
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final e in pair) Expanded(child: _Figure(entry: e)),
            if (pair.length == 1) const Spacer(),
          ],
        ),
      ));
    }
    return _buildFilledCard(
      padding: const EdgeInsets.all(16),
      child: Column(children: rows),
    );
  }

  /// Площадь в гектарах; нет значения — прочерк, а не «0».
  String _area(num? value) => value == null ? "—" : formatHectares(value);

  /// Неизвестно — прочерк, а не «Yöq».
  String _yesNo(bool? v) => v == null ? "—" : (v ? "Ha" : "Yöq");

  /// Форматирует ISO 8601 дату в читаемый формат: "dd.MM.yyyy HH:mm"
  String _formatDateTime(String? isoString) {
    if (isoString == null || isoString.isEmpty) return "Nomaʼlum";
    try {
      final dt = DateTime.parse(isoString).toLocal();
      final day = dt.day.toString().padLeft(2, '0');
      final month = dt.month.toString().padLeft(2, '0');
      final year = dt.year;
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$day.$month.$year $hour:$minute';
    } catch (_) {
      return isoString;
    }
  }

  Widget _buildCommentsList(BuildContext context, List<Comment> comments) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...comments.map((comment) => _buildCommentCard(context, comment)),
      ],
    );
  }

  Widget _buildModerationCommentsList(
      BuildContext context, List<_ModerationCommentDisplay> comments) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...comments
            .map((comment) => _buildModerationCommentCard(context, comment)),
      ],
    );
  }

  Widget _buildModerationCommentCard(
      BuildContext context, _ModerationCommentDisplay comment) {
    // Как даты создания/модерации: ISO со смещением → местное время.
    return _buildCommentBlock(
      context,
      moderation: true,
      date: comment.timestamp == null ? '' : _formatDateTime(comment.timestamp),
      author: comment.author,
      text: comment.text,
    );
  }

  Widget _buildCommentCard(BuildContext context, Comment comment) {
    return _buildCommentBlock(
      context,
      moderation: comment.isModeration,
      date: comment.createdAt.isEmpty ? '' : _formatDateTime(comment.createdAt),
      author: comment.createdBy?.fullName,
      text: comment.body,
    );
  }

  Widget _buildCommentBlock(
    BuildContext context, {
    required bool moderation,
    required String date,
    required String? author,
    required String text,
  }) {
    final c = context.colors;
    final hasAuthor = author != null && author.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: _buildFilledCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: hasAuthor
                      ? Text(
                          author,
                          style: AppTypography.labelSmall(context).copyWith(
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (date.isNotEmpty)
                  Text(
                    date,
                    style: AppTypography.caption(context).copyWith(
                      color: c.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: AppTypography.bodyLarge(context).copyWith(
                color: c.textPrimary,
              ),
            ),
            if (moderation) ...[
              const SizedBox(height: 8),
              // Метка автора, не статус: без «жёлтого» цвета ожидания,
              // который спорил бы со статусом «Rad etilgan».
              const AppStatusChip(
                label: "Moderatsiya",
                status: AppStatus.review,
                icon: Icons.shield_outlined,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailVm = ref.watch(plantationViewVM(widget.id));
    final mapVm = ref.watch(plantationMapMiniVM(widget.id));
    final c = context.colors;

    final plantation = detailVm.plantation;
    // Повторная загрузка (после редактирования) идёт поверх старых данных.
    final isLoading = detailVm.isLoading && plantation == null;
    final hasError = detailVm.errorMessage != null && plantation == null;
    // Используем статус из currentPlantation, если доступен, иначе из plantation
    final statusData = _resolveStatus(mapVm.currentPlantation, plantation);

    Widget? summaryCard;
    List<_InfoEntry> baseEntries = const [];
    List<_DetailSection> sections = const [];

    if (!isLoading && !hasError && plantation != null) {
      // Контур из ответа детали — сразу, не дожидаясь related-map.
      final raw = detailVm.rawJson;
      if (!_hasTriedToInitializeFromDetail &&
          raw != null &&
          mapVm.currentPlantation == null) {
        _hasTriedToInitializeFromDetail = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mapVm.currentPlantation == null) {
            mapVm.initializeFromDetailData(raw);
          }
        });
      }

      baseEntries = _buildBaseEntries(context, plantation, mapVm);
      summaryCard = _buildSummaryCard(
        context: context,
        plantation: plantation,
        mapVm: mapVm,
        statusData: statusData,
      );
      sections = _buildDetailSections(
        context: context,
        plantation: plantation,
        mapVm: mapVm,
        baseEntries: baseEntries,
        detailVm: detailVm,
      );
    }

    final Widget body;
    final String stateKey;
    if (hasError) {
      stateKey = 'error';
      body = ErrorStateWidget(
        errorMessage: detailVm.errorMessage!,
        onTap: detailVm.retry,
      );
    } else if (isLoading) {
      stateKey = 'loading';
      body = Center(child: CircularProgressIndicator(color: c.accent));
    } else {
      stateKey = 'content';
      final compact = Responsive.isCompact(context);
      final topInset = MediaQuery.of(context).padding.top;
      final name = mapVm.currentPlantation?.name?.trim();
      body = Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (n) {
              // Карта — 300 dp: бар появляется, когда она почти ушла.
              if (n.depth == 0) _collapsed.value = n.metrics.pixels > 236;
              return false;
            },
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Карта — от края до края, под статус-баром.
                  _buildMiniMap(context, mapVm),
                  Center(
                    child: ConstrainedBox(
                      // Шире общего Responsive.getMaxContentWidth: эта
                      // страница — сплошные короткие label+value строки
                      // (_buildInfoGrid), которые на планшете раскладываются
                      // в несколько колонок вместо пустых полей по бокам.
                      constraints: BoxConstraints(
                        maxWidth: compact
                            ? Responsive.getMaxContentWidth(context)
                            : 1400,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          compact ? AppSpacing.screenPadding : 8,
                          0,
                          compact ? AppSpacing.screenPadding : 8,
                          AppSpacing.lg + MediaQuery.of(context).padding.bottom,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (summaryCard != null) summaryCard,
                            for (int i = 0; i < sections.length; i++)
                              _Rise(
                                index: i,
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.lg,
                                  ),
                                  child:
                                      _buildSectionWidget(context, sections[i]),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Подложка статус-бара и заголовок: контент не идёт под системные
          // иконки, кнопка «назад» не лежит поверх строк.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<bool>(
              valueListenable: _collapsed,
              builder: (context, on, child) => IgnorePointer(
                ignoring: !on,
                child: AnimatedOpacity(
                  opacity: on ? 1 : 0,
                  duration: AppMotion.of(context, AppMotion.fast),
                  curve: AppMotion.easeOut,
                  child: child,
                ),
              ),
              child: Container(
                height: topInset + 64,
                padding: EdgeInsets.fromLTRB(72, topInset, 72, 0),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.background,
                  border: Border(
                    bottom: BorderSide(color: c.cardDivider, width: 0.5),
                  ),
                ),
                child: Text(
                  name != null && name.isNotEmpty
                      ? name
                      : "Plantatsiya maʼlumotlari",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headlineSmall(context)
                      .copyWith(color: c.textPrimary),
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            child: GlassIconButton(
              icon: Icons.arrow_back_ios_new_rounded,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => context.pop(),
            ),
          ),
        ],
      );
    }

    // Без app bar иконки статус-бара — по теме; над картой-шапкой их
    // перекрывает светлый стиль самой карты (_buildMiniMap).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: c.isDark ? _lightStatusBar : _darkStatusBar,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: stateKey == 'content'
            ? null
            : const CustomAppBarWidget(
                title: "Plantatsiya maʼlumotlari", canPop: true),
        body: AnimatedSwitcher(
          duration: AppMotion.of(context, AppMotion.page),
          child: KeyedSubtree(key: ValueKey(stateKey), child: body),
        ),
      ),
    );
  }

  Widget _buildSectionWidget(BuildContext context, _DetailSection section) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            children: [
              if (section.icon != null) ...[
                Icon(section.icon, size: 20, color: c.accent),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Text(
                  section.title,
                  style: AppTypography.headlineMedium(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        section.content,
      ],
    );
  }

  List<_InfoEntry> _buildBaseEntries(
    BuildContext context,
    EditPlantationModel plantation,
    PlantationMapViewVm mapVm,
  ) {
    final entries = <_InfoEntry>[
      if (plantation.id != null)
        _InfoEntry(
          "Plantatsiya ID",
          plantation.id.toString(),
          Icons.badge_outlined,
        ),
      if (plantation.gardenEstablishedYear != null)
        _InfoEntry(
          AppStrings.fieldGardenYear,
          plantation.gardenEstablishedYear.toString(),
          Icons.calendar_month_outlined,
        ),
      if (plantation.plantationType != null)
        _InfoEntry(
          "Plantatsiya turi",
          AppLocalizedMaps.plantationTypes[plantation.plantationType] ??
              "Nomaʼlum",
          Icons.category_outlined,
        ),
      if (_resolveTypeChoiceLabel(plantation) != null)
        _InfoEntry(
          "Yönaliş",
          _resolveTypeChoiceLabel(plantation)!,
          Icons.style_outlined,
        ),
      if (_resolveSubtypeLabel(plantation) != null)
        _InfoEntry(
          "Intensiv boğ turi",
          _resolveSubtypeLabel(plantation)!,
          Icons.bubble_chart_outlined,
        ),
      // Umumiy va sug'oriladigan maydon — в ключевых цифрах над секциями.
      _InfoEntry(
        "Böş maydon",
        _area(plantation.emptyArea),
        Icons.crop_square_outlined,
      ),
      _InfoEntry(
        "Yaroqsiz maydon",
        _area(plantation.notUsableArea),
        Icons.block_outlined,
      ),
      if (plantation.landType != null)
        _InfoEntry(
          "Yer turi",
          AppLocalizedMaps.yerTuri[plantation.landType] ?? "Nomaʼlum",
          Icons.terrain_outlined,
        ),
      if (plantation.fertilityScore != null)
        _InfoEntry(
          AppStrings.fieldFertilityScore,
          plantation.fertilityScore!.toStringAsFixed(1).replaceAll('.', ','),
          Icons.leaderboard_outlined,
        ),
      _InfoEntry(
        "Unumdormi",
        _yesNo(plantation.isFertile),
        plantation.isFertile == true
            ? Icons.check_circle
            : Icons.cancel_outlined,
      ),
      if (plantation.irrigationSystemsCount != null)
        _InfoEntry(
          "Suğoriş tizimlari",
          formatAmount(plantation.irrigationSystemsCount),
          Icons.precision_manufacturing_outlined,
        ),
      if (plantation.konturNumber != null &&
          plantation.konturNumber!.isNotEmpty)
        _InfoEntry(
          "Kontur raqamlari",
          plantation.konturNumber!.join(", "),
          Icons.numbers_outlined,
        ),
    ];

    return entries;
  }

  Widget _buildSummaryCard({
    required BuildContext context,
    required EditPlantationModel plantation,
    required PlantationMapViewVm mapVm,
    required (String, AppStatus) statusData,
  }) {
    final name = mapVm.currentPlantation?.name?.trim();
    final title = (name != null && name.isNotEmpty)
        ? name
        : AppStrings.plantationTitle(plantation.id ?? widget.id);

    final descriptionParts = <String>[];
    final typeLabel =
        AppLocalizedMaps.plantationTypes[plantation.plantationType];
    if (typeLabel != null) descriptionParts.add(typeLabel);
    final direction = _resolveTypeChoiceLabel(plantation);
    if (direction != null) descriptionParts.add(direction);
    if (plantation.gardenEstablishedYear != null) {
      descriptionParts.add("${plantation.gardenEstablishedYear} yil");
    }

    final highlightEntries = <_InfoEntry>[
      _InfoEntry(
        "Umumiy maydon",
        _area(plantation.totalArea),
        Icons.square_foot_outlined,
      ),
      _InfoEntry(
        "Suğoriladigan maydon",
        _area(plantation.irrigationArea),
        Icons.water_drop_outlined,
      ),
    ];

    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.headline3(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                if (descriptionParts.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    descriptionParts.join(" • "),
                    style: AppTypography.bodyLarge(context).copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                AppStatusChip(
                  label: statusData.$1,
                  status: statusData.$2,
                  fill: c.surface,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildFigures(context, highlightEntries),
        ],
      ),
    );
  }

  List<_DetailSection> _buildDetailSections({
    required BuildContext context,
    required EditPlantationModel plantation,
    required PlantationMapViewVm mapVm,
    required List<_InfoEntry> baseEntries,
    required _PlantationViewVm detailVm,
  }) {
    final sections = <_DetailSection>[];
    // Отклонённая: секция — «Moderatsiya», её комментарии — сразу под ней.
    // Те же источники, что у чипа (_resolveStatus). Запрос на удаление
    // не считаем отказом: «Rad etgan» к нему не относится.
    final isRejected = plantation.isRejected == true ||
        mapVm.currentPlantation?.isRejected == true;
    final moderationColor = isRejected
        ? context.colors.statusRejectedText
        : context.colors.statusApprovedText;

    // Секция с информацией о подтверждении/модерации — первой
    if (plantation.moderatedAt != null ||
        plantation.moderatedBy != null ||
        plantation.createdAt != null ||
        plantation.createdBy != null) {
      final createdByDisplay = detailVm.createdByName ??
          (plantation.createdBy != null ? 'ID: ${plantation.createdBy}' : null);
      final moderatedByDisplay = detailVm.moderatedByName ??
          (plantation.moderatedBy != null
              ? 'ID: ${plantation.moderatedBy}'
              : null);

      final moderationEntries = <_InfoEntry>[
        if (createdByDisplay != null)
          _InfoEntry(
            "Yaratgan",
            createdByDisplay,
            Icons.person_add_outlined,
          ),
        if (plantation.createdAt != null)
          _InfoEntry(
            "Yaratilgan vaqt",
            _formatDateTime(plantation.createdAt),
            Icons.access_time_outlined,
          ),
        if (moderatedByDisplay != null)
          _InfoEntry(
            isRejected ? "Rad etgan" : "Tasdiqlagan",
            moderatedByDisplay,
            Icons.verified_user_outlined,
            moderationColor,
          ),
        if (plantation.moderatedAt != null)
          _InfoEntry(
            isRejected ? "Rad etilgan vaqt" : "Tasdiqlangan vaqt",
            _formatDateTime(plantation.moderatedAt),
            Icons.schedule_outlined,
            moderationColor,
          ),
      ];

      if (moderationEntries.isNotEmpty) {
        sections.add(
          _DetailSection(
            title: isRejected
                ? "Moderatsiya"
                : _resolveStatus(mapVm.currentPlantation, plantation).$2 ==
                        AppStatus.approved
                    ? "Tasdiqlaş maʼlumotlari"
                    : "Yaratiliş maʼlumotlari",
            icon: Icons.verified_outlined,
            content: _buildMetricsCard(context, moderationEntries),
          ),
        );
      }
    }

    // Контур: площадь по чертежу, периметр, точки (статус — под заголовком)
    sections.add(
      _DetailSection(
        title: "Çegara",
        icon: Icons.map_outlined,
        content: _buildMapCard(
          context: context,
          plantation: plantation,
          mapVm: mapVm,
        ),
      ),
    );

    // Основная информация
    sections.add(
      _DetailSection(
        title: "Asosiy maʼlumotlar",
        icon: Icons.info_outline,
        content: _buildMetricsCard(context, baseEntries),
      ),
    );

    if (plantation.trellises?.isNotEmpty == true) {
      sections.add(
        _DetailSection(
          title: "Şpaller",
          icon: Icons.account_tree_outlined,
          content: _buildGroupedCard(
            context,
            plantation.trellises!
                .map((trellis) => [
                      _InfoEntry(
                        "Şpaller turi",
                        _resolveTrellisType(trellis.trellisType),
                        Icons.account_tree_outlined,
                      ),
                      _InfoEntry(
                        "Maydon",
                        _area(trellis.trellisInstalledArea),
                        Icons.square_foot_outlined,
                      ),
                      if (trellis.trellisCount != null)
                        _InfoEntry(
                          "Soni",
                          formatAmount(trellis.trellisCount),
                          Icons.countertops_outlined,
                        ),
                    ])
                .toList(),
          ),
        ),
      );
    }

    if (plantation.reservoirs?.isNotEmpty == true) {
      sections.add(
        _DetailSection(
          title: "Suv havzalari",
          icon: Icons.water_outlined,
          content: _buildGroupedCard(
            context,
            plantation.reservoirs!
                .map((reservoir) => [
                      _InfoEntry(
                        "Hovuz turi",
                        _resolveReservoirType(reservoir.reservoirType),
                        Icons.pool_outlined,
                      ),
                      _InfoEntry(
                        "Hajm",
                        _withUnit(reservoir.reservoirVolume, "m³"),
                        Icons.opacity_outlined,
                      ),
                    ])
                .toList(),
          ),
        ),
      );
    }

    if (plantation.investments?.isNotEmpty == true) {
      sections.add(
        _DetailSection(
          title: "Investitsiyalar",
          icon: Icons.account_balance_wallet_outlined,
          content: _buildGroupedCard(
            context,
            plantation.investments!
                .map((investment) => [
                      _InfoEntry(
                        "Turi",
                        investment.investType == 1 ? "Mahalliy" : "Xorijiy",
                        Icons.flag_outlined,
                      ),
                      _InfoEntry(
                        "Miqdor",
                        // Единицы — как в формах: söm и $.
                        _withUnit(investment.investmentAmount,
                            investment.investType == 1 ? "söm" : "\$"),
                        Icons.attach_money_outlined,
                      ),
                    ])
                .toList(),
          ),
        ),
      );
    }

    if (plantation.subsidies?.isNotEmpty == true) {
      sections.add(
        _DetailSection(
          title: "Subsidiyalar",
          icon: Icons.card_giftcard_outlined,
          content: _buildGroupedCard(
            context,
            plantation.subsidies!
                .map((subsidy) => [
                      if (subsidy.direction != null)
                        _InfoEntry(
                          "Yönaliş",
                          AppLocalizedMaps.subsidyTypes[subsidy.direction] ??
                              "Nomaʼlum",
                          Icons.category_outlined,
                        ),
                      if (subsidy.year != null)
                        _InfoEntry(
                          "Yil",
                          subsidy.year.toString(),
                          Icons.event_outlined,
                        ),
                      if (subsidy.contractNumber != null &&
                          subsidy.contractNumber!.isNotEmpty)
                        _InfoEntry(
                          "Şartnoma raqami",
                          subsidy.contractNumber!,
                          Icons.description_outlined,
                        ),
                      if (subsidy.amount != null)
                        _InfoEntry(
                          "Miqdor",
                          _withUnit(subsidy.amount, "söm"),
                          Icons.payments_outlined,
                        ),
                      _InfoEntry(
                        "Samaradorlik",
                        _yesNo(subsidy.efficiency),
                        subsidy.efficiency == true
                            ? Icons.check_circle_outline
                            : Icons.cancel_outlined,
                      ),
                    ])
                .toList(),
          ),
        ),
      );
    }

    // Добавляем секцию с комментариями при создании (не модерация)
    final regularComments = plantation.comments
        ?.where((comment) => comment.isModeration == false)
        .toList();
    if (regularComments != null && regularComments.isNotEmpty) {
      sections.add(
        _DetailSection(
          title: "Izohlar (yaratilganda)",
          icon: Icons.comment_outlined,
          content: _buildCommentsList(context, regularComments),
        ),
      );
    }

    // Добавляем секцию с комментариями модерации
    final moderationCommentsFromComments = plantation.comments
        ?.where((comment) => comment.isModeration == true)
        .toList();
    final moderationCommentsFromField = plantation.moderationComments;

    // Объединяем комментарии модерации из обоих источников
    final allModerationComments = <_ModerationCommentDisplay>[];

    // Добавляем из comments где is_moderation: true
    if (moderationCommentsFromComments != null) {
      for (var comment in moderationCommentsFromComments) {
        allModerationComments.add(_ModerationCommentDisplay(
          id: comment.id,
          text: comment.body,
          timestamp: comment.createdAt,
          author: comment.createdBy?.fullName,
        ));
      }
    }

    // Добавляем из moderation_comment
    if (moderationCommentsFromField != null) {
      for (var comment in moderationCommentsFromField) {
        if (comment.text != null && comment.text!.isNotEmpty) {
          allModerationComments.add(_ModerationCommentDisplay(
            id: comment.id,
            text: comment.text!,
            timestamp: null,
            author: "Moderator",
          ));
        }
      }
    }

    if (allModerationComments.isNotEmpty) {
      final section = _DetailSection(
        title: "Moderatsiya izohlari",
        icon: Icons.gavel_outlined,
        content: _buildModerationCommentsList(context, allModerationComments),
      );
      // Причину отказа — на первый экран, до карты и данных.
      if (isRejected) {
        sections.insert(0, section);
      } else {
        sections.add(section);
      }
    }

    if (plantation.fruitAreas?.isNotEmpty == true) {
      // Проверяем, есть ли экономически неэффективные зоны
      final inefficientFruits = plantation.fruitAreas!
          .where((fruit) => fruit.iqtisodiysamarasiz == true)
          .toList();
      final hasInefficientAreas = inefficientFruits.isNotEmpty;
      final totalInefficientArea = inefficientFruits.fold<double>(
        0.0,
        (sum, fruit) => sum + (fruit.economicInefficientArea ?? 0.0),
      );

      sections.add(
        _DetailSection(
          title: "Mevali hududlar",
          icon: Icons.eco_outlined,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildGroupedCard(
                context,
                plantation.fruitAreas!
                    .map((fruit) => [
                          _InfoEntry(
                            "Meva",
                            fruit.fruitName ?? "Nomaʼlum",
                            Icons.eco_outlined,
                          ),
                          if (fruit.varietyName != null)
                            _InfoEntry(
                              "Nav",
                              fruit.varietyName!,
                              Icons.local_florist_outlined,
                            ),
                          if (fruit.rootstockName != null)
                            _InfoEntry(
                              "Podvoy",
                              fruit.rootstockName!,
                              Icons.grass_outlined,
                            ),
                          _InfoEntry(
                            "Maydon",
                            _area(fruit.area),
                            Icons.square_foot_outlined,
                          ),
                          // У iqtisodiy samarasiz дата условная (бэк ставит 2023-01-01).
                          if (fruit.iqtisodiysamarasiz != true &&
                              (fruit.plantedDate != null ||
                                  fruit.plantedYear != null))
                            _InfoEntry(
                              "Ekilgan sana",
                              plantedDateLabel(
                                  fruit.plantedDate, fruit.plantedYear),
                              Icons.date_range_outlined,
                            ),
                          if (fruit.schema != null && fruit.schema!.isNotEmpty)
                            _InfoEntry(
                              "Ekiliş sxemasi",
                              fruit.schema!,
                              Icons.grid_view_outlined,
                            ),
                          if (fruit.kochatSoni != null)
                            _InfoEntry(
                              "Köçat soni",
                              formatAmount(fruit.kochatSoni),
                              Icons.spa_outlined,
                            ),
                        ])
                    .toList(),
              ),
              if (hasInefficientAreas) ...[
                const SizedBox(height: AppSpacing.lg),
                _buildInefficientAreaCard(context, totalInefficientArea),
              ],
            ],
          ),
        ),
      );
    }

    if (plantation.images?.isNotEmpty == true) {
      sections.add(
        _DetailSection(
          title: "Fotogalereya",
          icon: Icons.photo_library_outlined,
          content: _buildImagesCard(context, plantation.images!),
        ),
      );
    }

    // Add action buttons section
    sections.add(
      _DetailSection(
        title: "Harakatlar",
        icon: Icons.settings_outlined,
        content: _buildActionButtons(context, plantation, mapVm),
      ),
    );

    return sections;
  }

  (String, AppStatus) _resolveStatus(
    RelatedPlantation? relatedPlantation,
    EditPlantationModel? editPlantation,
  ) {
    // Объединяем данные из обоих источников через ||:
    // если ХОТЯ БЫ ОДИН источник подтверждает статус, используем его.
    // Это решает проблему, когда detail API возвращает is_checked: false,
    // а list/map API корректно возвращает is_checked: true.
    return plantationStatus(
      isDeleting: editPlantation?.isDeleting == true,
      isRejected: (editPlantation?.isRejected == true) ||
          (relatedPlantation?.isRejected == true),
      isChecked: (editPlantation?.isChecked == true) ||
          (relatedPlantation?.isChecked == true),
    );
  }

  Widget _buildMapCard({
    required BuildContext context,
    required EditPlantationModel plantation,
    required PlantationMapViewVm mapVm,
  }) {
    final perimeter = mapVm.currentPlantation == null
        ? null
        : mapVm.calculatePerimeter(mapVm.currentPlantation!.coordinates);

    // Используем chegaraArea из API, если доступно, иначе totalArea
    final chegaraAreaValue = plantation.chegaraArea ?? plantation.totalArea;

    final metrics = <_InfoEntry>[
      _InfoEntry(
        "Çegara maydon",
        _area(chegaraAreaValue != null && chegaraAreaValue > 0
            ? chegaraAreaValue
            : plantation.totalArea),
        Icons.landscape_outlined,
      ),
      if (perimeter != null && perimeter > 0)
        _InfoEntry(
          "Perimetr",
          formatMeters(perimeter),
          Icons.timeline_outlined,
        ),
      if (mapVm.currentPlantation?.coordinates.isNotEmpty ?? false)
        _InfoEntry(
          "Nuqtalar",
          mapVm.currentPlantation!.coordinates.length.toString(),
          Icons.straighten_outlined,
        ),
    ];

    // Сама карта — в шапке страницы (_buildMiniMap), здесь только цифры.
    return _buildMetricsCard(context, metrics);
  }

  /// Шапка-карта от края до края, под статус-баром. Статичная (lite mode):
  /// жесты отдаёт скроллу страницы, тап открывает полноэкранную карту.
  Widget _buildMiniMap(BuildContext context, PlantationMapViewVm mapVm) {
    final c = context.colors;
    final detail = ref.watch(plantationViewVM(widget.id)).plantation;
    final topInset = MediaQuery.of(context).padding.top;
    final height = 300.0 + topInset;

    Widget placeholder(Widget child) => Container(
          height: height,
          color: c.surfaceElevated,
          alignment: Alignment.center,
          padding: EdgeInsets.only(top: topInset),
          child: child,
        );

    final hasGeometry = mapVm.polygons.isNotEmpty ||
        mapVm.polylines.isNotEmpty ||
        mapVm.circles.isNotEmpty;

    // Контур из детали уже есть — ошибка соседей карту не прячет.
    if (!hasGeometry) {
      if (mapVm.isLoading) {
        return placeholder(CircularProgressIndicator(color: c.accent));
      }
      if (mapVm.errorMessage != null) {
        return placeholder(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.map_outlined, size: 36, color: c.textSecondary),
              const SizedBox(height: AppSpacing.sm),
              Text(
                mapVm.errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall(context)
                    .copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: mapVm.loadRelatedPlantations,
                child: const Text(AppStrings.buttonTryAgain),
              ),
            ],
          ),
        );
      }
      return placeholder(
        Text(
          "Koordinatalar topilmadi",
          style:
              AppTypography.bodySmall(context).copyWith(color: c.textSecondary),
        ),
      );
    }

    void openMap() => context.push(
          "${AppRouteNames.home}${AppRouteNames.plantationMapView}",
          // С JSON детали полноэкранная карта покажет контур и без related-map.
          extra: (widget.id, ref.read(plantationViewVM(widget.id)).rawJson),
        );

    // Над спутником иконки статус-бара всегда светлые.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _lightStatusBar,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: GoogleMap(
                  onMapCreated: mapVm.onMapCreated,
                  initialCameraPosition: CameraPosition(
                    target: mapVm.initialPosition,
                    zoom: 15,
                  ),
                  // Контент карты не прячется под статус-бар и стеклянную кнопку.
                  padding: EdgeInsets.only(top: topInset),
                  mapType: MapType.satellite,
                  polygons: {
                    ...mapVm.polygons,
                    // Нарисованные участки внутри контура (GA-32).
                    if (detail != null) ...subAreaPolygons(detail),
                  },
                  polylines: mapVm.polylines,
                  circles: mapVm.circles,
                  liteModeEnabled: true,
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  myLocationEnabled: false,
                  mapToolbarEnabled: false,
                  rotateGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  scrollGesturesEnabled: false,
                  zoomGesturesEnabled: false,
                  buildingsEnabled: false,
                  trafficEnabled: false,
                ),
              ),
            ),
            // Тап по всей карте; для экранного диктора — кнопка ниже.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: openMap,
              ),
            ),
            Positioned(
              right: 16,
              bottom: 12,
              child: GlassIconButton(
                icon: Icons.open_in_full_rounded,
                tooltip: "Xaritani oçiş",
                onPressed: openMap,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Метод _buildCoordinateSection удален по запросу пользователя

  /// push, а не go: «назад» с редактирования возвращает сюда — и деталь
  /// перечитывается, если там что-то сохранили.
  Future<void> _openEdit(String route, int id) async {
    // Экран правки возвращает true только после сохранения.
    final saved = await pushPlantation<Object?>(context, route, id);
    if (saved != true || !mounted) return;
    ref.read(plantationViewVM(widget.id)).retry();
    ref.read(plantationMapMiniVM(widget.id)).loadRelatedPlantations();
  }

  Widget _buildActionButtons(
    BuildContext context,
    EditPlantationModel plantation,
    PlantationMapViewVm mapVm,
  ) {
    final c = context.colors;
    // TODO: Disabled — allow editing/deleting even for confirmed plantations
    // final isChecked = plantation.isChecked ?? mapVm.currentPlantation?.isChecked ?? false;
    // if (isChecked) {
    //   return const SizedBox.shrink();
    // }

    final id = plantation.id;
    // Одна кнопка: режим (joyida / masofadan) выбирается в той же шторке,
    // что и из списка плантаций. Строки-списком не читались как кнопки.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: id == null
                    ? null
                    : () async {
                        final route = await showEditModeSheet(context);
                        if (route != null && mounted) _openEdit(route, id);
                      },
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
                icon: const Icon(Icons.edit_outlined, size: 22),
                label: const Text("Tahrirlaş"),
              ),
            ),
            const SizedBox(width: AppSpacing.ms),
            SizedBox.square(
              dimension: 52,
              child: OutlinedButton(
                onPressed: id == null
                    ? null
                    : () => _handleDelete(context, plantation, mapVm),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.destructive,
                  side: BorderSide(color: c.destructive, width: 1.5),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size.square(52),
                ),
                child: Tooltip(
                  message: AppStrings.buttonDelete,
                  child: const Icon(Icons.delete_outline_rounded, size: 22),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          "Joyida yoki masofadan — keyingi qadamda tanlanadi",
          textAlign: TextAlign.center,
          style:
              AppTypography.caption(context).copyWith(color: c.textSecondary),
        ),
      ],
    );
  }

  void _handleDelete(
    BuildContext context,
    EditPlantationModel plantation,
    PlantationMapViewVm mapVm,
  ) {
    // Тот же || двух источников, что и в шапке (_resolveStatus): иначе
    // шапка «Tasdiqlangan», а удаление открывается.
    final isChecked = plantation.isChecked == true ||
        mapVm.currentPlantation?.isChecked == true;

    if (isChecked) {
      // Подтверждённую плантацию удалить нельзя — показываем модальное окно
      _showCannotDeleteDialog(context);
      return;
    }

    // Не подтверждённая — показываем диалог с комментарием
    _showDeleteWithReasonDialog(context, plantation);
  }

  /// Модальное окно: удалить нельзя (is_checked == true)
  void _showCannotDeleteDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.block, size: 48),
        iconColor: context.colors.destructive,
        title: const Text("Öçirib bölmaydi"),
        content: const Text(
          "Tasdiqlangan plantatsiyani öçirib bölmaydi. "
          "Iltimos, administrator bilan boğlaning.",
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Tuşunarli"),
          ),
        ],
      ),
    );
  }

  /// Диалог удаления с комментарием (is_checked == false)
  void _showDeleteWithReasonDialog(
    BuildContext context,
    EditPlantationModel plantation,
  ) {
    // Диалог открыт до ответа: спиннер на кнопке, повторный тап невозможен.
    var deleting = false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => PopScope(
          canPop: !deleting,
          child: DeleteConfirmationDialog(
            isDeleting: deleting,
            onConfirm: (reason) async {
              setDialogState(() => deleting = true);
              await _deletePlantationWithReason(context, plantation.id, reason,
                  closeDialog: () {
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              });
            },
            onCancel: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
    );
  }

  Future<void> _deletePlantationWithReason(
    BuildContext context,
    int? plantationId,
    String reason, {
    required VoidCallback closeDialog,
  }) async {
    if (plantationId == null) return closeDialog();

    final vm = ref.read(homePageVM.notifier);
    var result = false;
    try {
      result = await vm.deletePlantationPermanently(
        id: plantationId,
        reason: reason,
      );
    } catch (e) {
      debugPrint("Delete error: $e");
    }

    // Ровно один pop диалога: после него его context ещё жив (анимация).
    closeDialog();
    if (!context.mounted) return;
    if (result) {
      AppSnackBar.success(context,
          message: vm.deletMessage ?? "Öçiriş sörovi moderatsiyaga yuborildi");
      context.pop();
    } else {
      AppSnackBar.error(context,
          message: vm.deletMessage ?? "Öçirişda xatolik yuz berdi");
    }
  }

  // Метод _buildCoordinateChip удален по запросу пользователя

  /// Inset-grouped карточка: `surfaceVariant`, радиус 24, без рамки и тени.
  /// Material — чтобы InkWell строк внутри давал отклик в пределах радиуса.
  Widget _buildFilledCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 16),
  }) {
    return Material(
      color: context.colors.surfaceVariant,
      borderRadius: BorderRadius.circular(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }

  Widget _buildMetricsCard(
    BuildContext context,
    List<_InfoEntry> entries,
  ) {
    if (entries.isEmpty) {
      return _buildFilledCard(
        padding: const EdgeInsets.all(16),
        child: Text(
          "Maʼlumot yöq",
          style: AppTypography.bodySmall(context).copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      );
    }

    return _buildFilledCard(
      child: _buildInfoGrid(context, entries),
    );
  }

  Widget _buildGroupedCard(
    BuildContext context,
    List<List<_InfoEntry>> groups,
  ) {
    if (groups.isEmpty) {
      return _buildFilledCard(
        padding: const EdgeInsets.all(16),
        child: Text(
          "Maʼlumot yöq",
          style: AppTypography.bodySmall(context).copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      );
    }

    return _buildFilledCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int index = 0; index < groups.length; index++) ...[
            // Между группами — полная линия толще строковой.
            if (index > 0)
              Divider(
                  height: 1, thickness: 1, color: context.colors.cardDivider),
            _buildInfoGrid(context, groups[index]),
          ],
        ],
      ),
    );
  }

  String _photoTag(int index, String url) => 'plantation-photo-$index-$url';

  Widget _buildImagesCard(BuildContext context, List<String> images) {
    final c = context.colors;
    if (images.isEmpty) {
      return _buildFilledCard(
        padding: const EdgeInsets.all(16),
        child: Text(
          "Rasmlar mavjud emas",
          style: AppTypography.bodySmall(context).copyWith(
            color: c.textSecondary,
          ),
        ),
      );
    }

    final fill = c.fieldFill;
    return _buildFilledCard(
      padding: const EdgeInsets.all(12),
      child: GridView.builder(
        // Без явного padding GridView берёт отступы safe area из MediaQuery —
        // пустая полоса над и под фото.
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: images.length,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 140,
          crossAxisSpacing: AppSpacing.sm,
          mainAxisSpacing: AppSpacing.sm,
        ),
        itemBuilder: (context, index) {
          final imageUrl = images[index];
          return Semantics(
            button: true,
            label: "Rasmni oçiş",
            child: GestureDetector(
              onTap: () => _openGallery(context, images, index),
              child: Hero(
                tag: _photoTag(index, imageUrl),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: fill,
                      alignment: Alignment.center,
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.accent,
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: fill,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: c.textTertiary,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInefficientAreaCard(
    BuildContext context,
    double totalInefficientArea,
  ) {
    final c = context.colors;
    return _buildFilledCard(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded,
                color: c.statusPendingText, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Iqtisodiy samarasiz maydon",
                style: AppTypography.bodyLarge(context).copyWith(
                  color: c.textPrimary,
                ),
              ),
            ),
            Text(
              _area(totalInefficientArea),
              style: AppTypography.bodyLarge(context).copyWith(
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Строки «подпись — значение» с волосяной линией между ними. На
  /// широком экране — в несколько колонок, чтобы не было пустых полей.
  Widget _buildInfoGrid(BuildContext context, List<_InfoEntry> entries) {
    final effectiveEntries =
        entries.where((entry) => entry.value.trim().isNotEmpty).toList();

    if (effectiveEntries.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 24.0;
        final availableWidth = constraints.maxWidth;
        final columns = ((availableWidth + gap) / (340 + gap))
            .floor()
            .clamp(1, effectiveEntries.length.clamp(1, 3));
        final tileWidth = (availableWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          children: [
            for (int i = 0; i < effectiveEntries.length; i++)
              SizedBox(
                width: tileWidth,
                child: _InfoTile(
                  entry: effectiveEntries[i],
                  showDivider: i >= columns,
                ),
              ),
          ],
        );
      },
    );
  }

  String? _resolveTypeChoiceLabel(EditPlantationModel plantation) {
    final typeChoice = plantation.types?.typeChoice;
    if (typeChoice == null) return null;

    switch (plantation.plantationType ?? plantation.types?.plantationType) {
      case 1:
        return AppLocalizedMaps.bogTypes[typeChoice];
      case 2:
        return AppLocalizedMaps.uzumTypes[typeChoice];
      case 3:
        return AppLocalizedMaps.issiqxonaTypes[typeChoice];
      default:
        return null;
    }
  }

  String? _resolveSubtypeLabel(EditPlantationModel plantation) {
    final subtype = plantation.types?.subtype;
    if (subtype == null) return null;
    if ((plantation.plantationType ?? plantation.types?.plantationType) == 1) {
      return AppLocalizedMaps.bogSubtypes[subtype];
    }
    return null;
  }

  String _resolveTrellisType(int? trellisType) {
    switch (trellisType) {
      case 1:
        return "Temir şpaller";
      case 2:
        return "Beton şpaller";
      default:
        return "Nomaʼlum";
    }
  }

  String _resolveReservoirType(int? type) {
    switch (type) {
      case 1:
        return "Beton suv havzasi";
      case 2:
        return "Qoplamali suv havzasi";
      default:
        return "Nomaʼlum";
    }
  }

  /// Полноэкранный просмотр с Hero от плитки сетки и листанием.
  void _openGallery(BuildContext context, List<String> images, int initial) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: AppMotion.of(context, AppMotion.page),
        reverseTransitionDuration: AppMotion.of(context, AppMotion.pageReverse),
        pageBuilder: (context, animation, secondaryAnimation) => _PhotoViewer(
          images: images,
          initial: initial,
          tagOf: _photoTag,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }
}

/// Просмотр фото: всегда тёмный фон (как в прототипе), InteractiveViewer
/// для зума, PageView для листания, стеклянная кнопка закрытия.
class _PhotoViewer extends StatefulWidget {
  final List<String> images;
  final int initial;
  final String Function(int, String) tagOf;

  const _PhotoViewer({
    required this.images,
    required this.initial,
    required this.tagOf,
  });

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _controller =
      PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  /// Фото увеличено — свайп двигает его, а не листает страницы.
  bool _zoomed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.images.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _lightStatusBar,
      child: Scaffold(
        backgroundColor: design_colors.AppColors.darkBackground,
        body: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (i) => setState(() {
                _page = i;
                _zoomed = false;
              }),
              itemCount: count,
              itemBuilder: (context, index) {
                final imageUrl = widget.images[index];
                return Center(
                  child: Hero(
                    tag: widget.tagOf(index, imageUrl),
                    child: _ZoomablePhoto(
                      onZoomChanged: (z) {
                        if (z != _zoomed) setState(() => _zoomed = z);
                      },
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.contain,
                        placeholder: (context, url) => const SizedBox.square(
                          dimension: 240,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: design_colors.AppColors.darkTextPrimary,
                            ),
                          ),
                        ),
                        errorWidget: (context, url, error) => SizedBox.square(
                          dimension: 240,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.broken_image_outlined,
                                  size: 48,
                                  color:
                                      design_colors.AppColors.darkTextTertiary),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                "Rasm yuklanmadi",
                                style:
                                    AppTypography.bodySmall(context).copyWith(
                                  color:
                                      design_colors.AppColors.darkTextPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              child: GlassIconButton(
                icon: Icons.close_rounded,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            if (count > 1)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                right: 16,
                height: 48,
                child: Center(
                  child: Text(
                    "${_page + 1} / $count",
                    style: AppTypography.bodyLarge(context).copyWith(
                      color: design_colors.AppColors.darkTextPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// InteractiveViewer, который сообщает, увеличено ли фото.
class _ZoomablePhoto extends StatefulWidget {
  final Widget child;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomablePhoto({required this.child, required this.onZoomChanged});

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _transform = TransformationController();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      transformationController: _transform,
      onInteractionEnd: (_) =>
          widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1.01),
      child: widget.child,
    );
  }
}

/// Ключевая цифра: подпись caption над значением title табличными цифрами.
class _Figure extends StatelessWidget {
  final _InfoEntry entry;
  const _Figure({required this.entry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          entry.label,
          style: AppTypography.caption(context).copyWith(
            color: c.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          entry.value,
          style: AppTypography.title(context).copyWith(
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Появление секции: fade + подъём на 8 dp, 250 мс; первые три — с шагом
/// 20 мс, чтобы вся волна укладывалась в 300 мс.
class _Rise extends StatelessWidget {
  final int index;
  final Widget child;

  const _Rise({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations || index >= 3) return child;
    final delay = index * 20;
    final total = AppMotion.normal.inMilliseconds + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: AppMotion.easeOut),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child),
      ),
    );
  }
}

class _InfoEntry {
  final String label;
  final String value;
  final IconData? icon;
  final Color? statusColor;

  const _InfoEntry(
    this.label,
    this.value, [
    this.icon,
    this.statusColor,
  ]);
}

class _InfoTile extends StatelessWidget {
  final _InfoEntry entry;
  final bool showDivider;

  const _InfoTile({required this.entry, this.showDivider = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showDivider)
          Divider(height: 0.5, thickness: 0.5, color: c.cardDivider),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            // Значение — по своей ширине (до 60 %) и вправо, метка — остаток:
            // значения всех строк стоят на одном правом крае.
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      entry.label,
                      style: AppTypography.bodyLarge(context).copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: constraints.maxWidth * 0.6),
                    child: Text.rich(
                      TextSpan(children: [
                        // Точка статуса — в строке текста, у первой строки.
                        if (entry.statusColor != null)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: entry.statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                        TextSpan(text: entry.value),
                      ]),
                      textAlign: TextAlign.end,
                      textWidthBasis: TextWidthBasis.longestLine,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge(context).copyWith(
                        color: c.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Кнопка режима редактирования с подзаголовком, поясняющим её охват —
/// «Tahrirlash (joyida)» и «Tahrirlash (masofadan)» иначе неотличимы для
/// юзера без объяснения, какие поля где (см.
/// docs/superpowers/specs/2026-08-13-remote-edit-design.md).
// Вспомогательный класс для отображения комментариев модерации
class _ModerationCommentDisplay {
  final int? id;
  final String text;
  final String? timestamp;
  final String? author;

  _ModerationCommentDisplay({
    this.id,
    required this.text,
    this.timestamp,
    this.author,
  });
}

/// Сумма или объём с единицей; не число — «—» без единицы.
String _withUnit(Object? value, String unit) {
  final s = formatAmount(value);
  return s == "—" ? s : "$s\u00A0$unit";
}
