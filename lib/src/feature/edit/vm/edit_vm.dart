import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:geolocator/geolocator.dart';
import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart'
    show Coordinate;
import 'package:agro_employee_public/src/feature/detail_page/vm/sub_area_form.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';
import 'package:agro_employee_public/src/feature/google_map/map_geometry.dart'
    show polygonAreaHa;
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import '../view/widget/edit_fruit_bottom_shit.dart';

import '../../../core/setting/setup.dart';
import '../../../../design_system/components/banners.dart';
import '../../../../localization/app_strings.dart';
import '../../../data/model/response/api_response.dart';
import '../../../data/model/fruits/fruit_model.dart';
import '../../../data/model/fruits/fruit_rootstocks_model.dart';
import '../../../data/model/fruits/fruit_verity_modell.dart';
import '../../../core/utils/date_utils.dart'
    show plantedDateForApi, plantedDateFromApi;
import '../../../core/utils/geo_utils.dart';
import '../../../core/utils/thousands_separator_input_formatter.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/draft_store.dart';
import '../../../core/queue/upload_queue_provider.dart';
import '../../../core/queue/upload_queue_service.dart';
import '../../../core/utils/api_error_parser.dart';
import '../../../core/utils/network_error_utils.dart';
import '../../../core/utils/network_utils.dart';
import '../../../core/utils/sanitization_utils.dart';
import '../../../core/utils/utils.dart';
import '../../../core/utils/uz_text.dart';
import 'edit_input_rules.dart';
import '../../detail_page/view/widgets/form_style.dart' show showFormSheet;

final editVm = ChangeNotifierProvider.autoDispose<EditVM>((ref) {
  return EditVM();
});
final switchInvestmentXorjiy = StateProvider<bool>((ref) => false);
final switchInvestmentMahhalliy = StateProvider<bool>((ref) => false);
final switchTomchi = StateProvider<bool>((ref) => false);
final switchTrellisBeton = StateProvider<bool>((ref) => false);
final switchTrellisTemir = StateProvider<bool>((ref) => false);
final switchTrellis = StateProvider<bool>((ref) => false);
final switchReservoirs = StateProvider<bool>((ref) => false);
final switchReservoirsBeton = StateProvider<bool>((ref) => false);
final switchReservoirsQoplamali = StateProvider<bool>((ref) => false);
final switchFenced = StateProvider<bool>((ref) => false);
final switchIsFertile = StateProvider<bool>((ref) => false);
final switchSubsidiya = StateProvider<bool>((ref) => false);
final switchEfficiency = StateProvider<bool>((ref) => false);
final switchIqtisodiy = StateProvider<bool>((ref) => false);

/// Переключатели формы, которые попадают в черновик и в проверку правок.
final _draftSwitches = <String, StateProvider<bool>>{
  "investmentXorjiy": switchInvestmentXorjiy,
  "investmentMahhalliy": switchInvestmentMahhalliy,
  "tomchi": switchTomchi,
  "trellis": switchTrellis,
  "trellisTemir": switchTrellisTemir,
  "trellisBeton": switchTrellisBeton,
  "reservoirs": switchReservoirs,
  "reservoirsBeton": switchReservoirsBeton,
  "reservoirsQoplamali": switchReservoirsQoplamali,
  "isFertile": switchIsFertile,
  "subsidiya": switchSubsidiya,
};

// Имя из справочника и из плантации/черновика могут быть в разных алфавитах.
bool _sameName(String? a, String? b) =>
    a != null && b != null && uzSearchKey(a) == uzSearchKey(b);

/// Итог отправки фото по «Saqlaş» ([EditVM.syncPhotos]).
typedef PhotoSyncResult = ({int failedUploads, int lost, int failedDeletes});

class EditVM extends ChangeNotifier with SubAreaForm {
  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  String _norm(String v) => v.trim().replaceAll(',', '.');
  double? _num(TextEditingController c) => double.tryParse(_norm(c.text));

  late double unumdorlikValue;
  TextEditingController notUsableArea = TextEditingController();
  TextEditingController emptyArea = TextEditingController();
  TextEditingController dealNumberController = TextEditingController();
  TextEditingController resolutionNumberController = TextEditingController();
  DateTime? dealDate;
  DateTime? resolutionDate;

  void setDealDate(DateTime? date) {
    dealDate = date;
    _clearErroredField();
    notifyListeners();
  }

  void setResolutionDate(DateTime? date) {
    resolutionDate = date;
    _clearErroredField();
    notifyListeners();
  }

  TextEditingController investmentXorijiyAmount = TextEditingController();
  TextEditingController investmentMahhalliyAmount = TextEditingController();
  TextEditingController irrigationAreaController = TextEditingController();
  TextEditingController irrigationSystemsCount = TextEditingController();
  TextEditingController subsidiyaYear = TextEditingController();
  TextEditingController subsidiyaContract = TextEditingController();
  TextEditingController subsidiyaAmount = TextEditingController();
  TextEditingController trellisTemirInstalledArea = TextEditingController();
  TextEditingController trellisTemirCount = TextEditingController();
  TextEditingController trellisBetonInstalledArea = TextEditingController();
  TextEditingController trellisBetonCount = TextEditingController();
  // Списки для хранения нескольких резервуаров каждого типа
  final List<TextEditingController> reservoirsBetonliVolumes = [];
  final List<TextEditingController> reservoirsQoplamaliVolumes = [];

  // Старые контроллеры для обратной совместимости
  late final TextEditingController reservoirsBetonliVolume =
      TextEditingController();
  late final TextEditingController reservoirsQoplamaliVolume =
      TextEditingController();

  // Инициализация: добавляем один контроллер по умолчанию
  void initializeReservoirs() {
    if (reservoirsBetonliVolumes.isEmpty) {
      reservoirsBetonliVolumes.add(reservoirsBetonliVolume);
    }
    if (reservoirsQoplamaliVolumes.isEmpty) {
      reservoirsQoplamaliVolumes.add(reservoirsQoplamaliVolume);
    }
  }

  // Методы для управления списками резервуаров
  void addBetonReservoir() {
    reservoirsBetonliVolumes.add(TextEditingController());
    notifyListeners();
  }

  void removeBetonReservoir(int index) {
    // Всегда оставляем хотя бы один контроллер
    if (index >= 0 &&
        index < reservoirsBetonliVolumes.length &&
        reservoirsBetonliVolumes.length > 1) {
      final controller = reservoirsBetonliVolumes[index];
      // Если это основной контроллер, заменяем его на следующий
      if (controller == reservoirsBetonliVolume) {
        if (reservoirsBetonliVolumes.length > 1) {
          final nextController = reservoirsBetonliVolumes[1];
          // Копируем значение из следующего контроллера
          reservoirsBetonliVolume.text = nextController.text;
          // Удаляем следующий контроллер вместо основного
          nextController.dispose();
          reservoirsBetonliVolumes.removeAt(1);
        }
      } else {
        // Удаляем дополнительный контроллер
        controller.dispose();
        reservoirsBetonliVolumes.removeAt(index);
      }
      notifyListeners();
    }
  }

  void addQoplamaliReservoir() {
    reservoirsQoplamaliVolumes.add(TextEditingController());
    notifyListeners();
  }

  void removeQoplamaliReservoir(int index) {
    // Всегда оставляем хотя бы один контроллер
    if (index >= 0 &&
        index < reservoirsQoplamaliVolumes.length &&
        reservoirsQoplamaliVolumes.length > 1) {
      final controller = reservoirsQoplamaliVolumes[index];
      // Если это основной контроллер, заменяем его на следующий
      if (controller == reservoirsQoplamaliVolume) {
        if (reservoirsQoplamaliVolumes.length > 1) {
          final nextController = reservoirsQoplamaliVolumes[1];
          // Копируем значение из следующего контроллера
          reservoirsQoplamaliVolume.text = nextController.text;
          // Удаляем следующий контроллер вместо основного
          nextController.dispose();
          reservoirsQoplamaliVolumes.removeAt(1);
        }
      } else {
        // Удаляем дополнительный контроллер
        controller.dispose();
        reservoirsQoplamaliVolumes.removeAt(index);
      }
      notifyListeners();
    }
  }

  /// Оставляет по одному пустому полю объёма каждого типа; остальные
  /// контроллеры освобождает.
  void resetReservoirs() {
    for (final c in [
      ...reservoirsBetonliVolumes,
      ...reservoirsQoplamaliVolumes
    ]) {
      if (c != reservoirsBetonliVolume && c != reservoirsQoplamaliVolume) {
        c.dispose();
      }
    }
    reservoirsBetonliVolumes
      ..clear()
      ..add(reservoirsBetonliVolume..clear());
    reservoirsQoplamaliVolumes
      ..clear()
      ..add(reservoirsQoplamaliVolume..clear());
    notifyListeners();
  }

  TextEditingController cultivatedArea = TextEditingController();
  TextEditingController sxema1 = TextEditingController();
  TextEditingController sxema2 = TextEditingController();
  TextEditingController konturInputController = TextEditingController();
  TextEditingController commentsController = TextEditingController();

  /// Контроллеры формы по ключу черновика.
  Map<String, TextEditingController> get _draftControllers => {
        "notUsableArea": notUsableArea,
        "emptyArea": emptyArea,
        "dealNumber": dealNumberController,
        "resolutionNumber": resolutionNumberController,
        "investmentXorijiyAmount": investmentXorijiyAmount,
        "investmentMahhalliyAmount": investmentMahhalliyAmount,
        "irrigationArea": irrigationAreaController,
        "irrigationSystemsCount": irrigationSystemsCount,
        "trellisTemirInstalledArea": trellisTemirInstalledArea,
        "trellisTemirCount": trellisTemirCount,
        "trellisBetonInstalledArea": trellisBetonInstalledArea,
        "trellisBetonCount": trellisBetonCount,
        "comments": commentsController,
      };

  /// Снимок всего, что пользователь может поменять на форме: по нему
  /// определяем несохранённые правки и пишем черновик. Фото сюда не входят —
  /// они уходят на сервер (или в офлайн-очередь) сразу при выборе.
  Map<String, dynamic> _formState(WidgetRef ref) => {
        "controllers": {
          for (final e in _draftControllers.entries) e.key: e.value.text,
        },
        "reservoirs_beton": [for (final c in reservoirsBetonliVolumes) c.text],
        "reservoirs_qoplamali": [
          for (final c in reservoirsQoplamaliVolumes) c.text
        ],
        "kontur_numbers": konturNumbers,
        ...subAreaDraft(),
        "switches": {
          for (final e in _draftSwitches.entries) e.key: ref.read(e.value),
        },
        "types": [
          _selectedPlantationType,
          _selectedBogType,
          _selectedBogSubtype,
          _selectedUzumType,
          _selectedIssiqxonaType,
          _selectedYerTuriMap,
        ],
        "fertility": unumdorlikValue,
        "garden_year": _selectedDate?.year,
        "deal_date": dealDate?.toIso8601String(),
        "resolution_date": resolutionDate?.toIso8601String(),
        "fruit_areas": [
          for (final f in selectedDetails)
            {
              ...f.toJson(),
              "fruit_name": f.fruitName,
              "variety_name": f.varietyName,
              "rootstock_name": f.rootstockName,
            }
        ],
        "subsidies": [for (final s in selectedEditSubsidy) s.toJson()],
      };

  /// Снимок сразу после загрузки с сервера; null — форма ещё не загружена
  /// (или уже сохранена — тогда черновик больше не пишется).
  String? _loadedState;

  /// Формат черновика; черновики без него (старые версии) отбрасываются.
  static const int _draftVersion = 2;

  bool hasUnsavedChanges(WidgetRef ref) {
    final loaded = _loadedState;
    if (loaded == null) return false;
    return jsonEncode(_formState(ref)) != loaded ||
        hasUnsavedPhotos ||
        contourChanged ||
        dealFilePath != null ||
        resolutionFilePath != null;
  }

  /// Экран черновика: remote-экран не применяет черновик joyida (в нём
  /// физические поля — remote отправил бы их без GPS-проверки) и наоборот.
  static String _draftScreen(bool remote) => remote ? "remote" : "joyida";

  /// Черновика нет или он этого экрана. Файл черновика на плантацию один:
  /// чужой не стираем и не перезаписываем. ponytail: правки второго экрана
  /// поверх чужого черновика при выгрузке ОС теряются; файл на экран, если
  /// это станет важно.
  Future<bool> _draftIsOwn(int plantationId, bool remote) async {
    final d = await DraftStore.instance.readEditDraft(plantationId);
    return d == null || (d["screen"] ?? "joyida") == _draftScreen(remote);
  }

  /// Выход с экрана: стирает черновик, только если он этого экрана.
  Future<void> clearDraftIfOwn(int plantationId, {bool remote = false}) async {
    try {
      if (await _draftIsOwn(plantationId, remote)) {
        await DraftStore.instance.clearEditDraft(plantationId);
      }
    } catch (e) {
      debugPrint("EditVM: clearDraftIfOwn failed: $e");
    }
  }

  /// Ключи черновика, которые есть на remote-экране. Остальные (площади,
  /// типы, фрукты, шпалеры, резервуары) remote отправил бы без GPS-проверки
  /// поверх, возможно, более свежих данных — их не восстанавливаем.
  static const _remoteDraftControllers = {
    "dealNumber",
    "resolutionNumber",
    "investmentXorijiyAmount",
    "investmentMahhalliyAmount",
    "comments",
  };
  static const _remoteDraftSwitches = {
    "investmentXorjiy",
    "investmentMahhalliy",
    "isFertile",
    "subsidiya",
  };

  /// Черновик на случай, если ОС убьёт приложение посреди правки. Пишется
  /// только при несохранённых изменениях, иначе стирается — чтобы старый
  /// черновик не перекрыл свежие данные с сервера при следующем открытии.
  Future<void> saveDraftSnapshot(WidgetRef ref, int plantationId,
      {bool remote = false}) async {
    if (_loadedState == null) return;
    try {
      if (!await _draftIsOwn(plantationId, remote)) return;
      if (!hasUnsavedChanges(ref)) {
        await DraftStore.instance.clearEditDraft(plantationId);
        return;
      }
      await DraftStore.instance.writeEditDraft(plantationId, {
        ..._formState(ref),
        "v": _draftVersion,
        "screen": _draftScreen(remote),
        "user": userId,
        "saved_at": DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint("EditVM: saveDraftSnapshot failed: $e");
    }
  }

  /// Восстанавливает черновик поверх загруженных данных. true — черновик
  /// был и применён.
  Future<bool> restoreDraft(WidgetRef ref, int plantationId,
      {bool remote = false}) async {
    if (_loadedState == null) return false;
    try {
      final d = await DraftStore.instance.readEditDraft(plantationId);
      if (d == null) return false;
      if ((d["screen"] ?? "joyida") != _draftScreen(remote)) return false;
      // Черновик прежней версии приложения (писался при каждом сворачивании
      // и не стирался) или другого пользователя — не применяем.
      if (d["v"] != _draftVersion || d["user"] != userId) {
        await DraftStore.instance.clearEditDraft(plantationId);
        return false;
      }

      final controllers = d["controllers"];
      if (controllers is Map) {
        for (final e in _draftControllers.entries) {
          if (remote && !_remoteDraftControllers.contains(e.key)) continue;
          final v = controllers[e.key];
          if (v is String) e.value.text = v;
        }
      }
      void restoreReservoirs(Object? raw, List<TextEditingController> list,
          TextEditingController first) {
        if (raw is! List || raw.isEmpty) return;
        first.text = raw.first.toString();
        for (final v in raw.skip(1)) {
          list.add(TextEditingController(text: v.toString()));
        }
      }

      final beton = remote ? null : d["reservoirs_beton"];
      final qoplamali = remote ? null : d["reservoirs_qoplamali"];
      if (beton is List || qoplamali is List) {
        final betonText = reservoirsBetonliVolume.text;
        final qoplamaliText = reservoirsQoplamaliVolume.text;
        resetReservoirs();
        reservoirsBetonliVolume.text = betonText;
        reservoirsQoplamaliVolume.text = qoplamaliText;
      }
      restoreReservoirs(
          beton, reservoirsBetonliVolumes, reservoirsBetonliVolume);
      restoreReservoirs(
          qoplamali, reservoirsQoplamaliVolumes, reservoirsQoplamaliVolume);
      final kontur = d["kontur_numbers"];
      if (kontur is List) {
        konturNumbers = [for (final k in kontur) k.toString()];
      }
      final switches = d["switches"];
      if (switches is Map) {
        for (final e in _draftSwitches.entries) {
          if (remote && !_remoteDraftSwitches.contains(e.key)) continue;
          final v = switches[e.key];
          if (v is bool) ref.read(e.value.notifier).state = v;
        }
      }
      final types = remote ? null : d["types"];
      if (types is List && types.length == 6) {
        int? t(int i) => types[i] is int ? types[i] as int : null;
        _selectedPlantationType = t(0);
        _selectedBogType = t(1);
        _selectedBogSubtype = t(2);
        _selectedUzumType = t(3);
        _selectedIssiqxonaType = t(4);
        _selectedYerTuriMap = t(5);
      }
      final fertility = remote ? null : d["fertility"];
      if (fertility is num) unumdorlikValue = fertility.toDouble();
      final year = d["garden_year"];
      if (year is int) {
        _selectedDate = DateTime(year);
        plantationModel.gardenEstablishedYear = year;
      }
      if (d.containsKey("deal_date")) {
        dealDate = DateTime.tryParse(d["deal_date"]?.toString() ?? '');
      }
      if (d.containsKey("resolution_date")) {
        resolutionDate =
            DateTime.tryParse(d["resolution_date"]?.toString() ?? '');
      }
      if (!remote) restoreSubAreaDraft(d);
      final fruits = remote ? null : d["fruit_areas"];
      if (fruits is List) {
        selectedDetails = [
          for (final f in fruits.whereType<Map<String, dynamic>>())
            FruitArea.fromJson(f)
        ];
      }
      final subsidies = d["subsidies"];
      if (subsidies is List) {
        selectedEditSubsidy = [
          for (final s in subsidies.whereType<Map<String, dynamic>>())
            Subsidy.fromJson(s)
        ];
      }
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("EditVM: restoreDraft failed: $e");
      return false;
    }
  }

  List<String> konturNumbers = [];
  List<Subsidy> selectedEditSubsidy = [];
  final ImagePicker _picker = ImagePicker();
  // image_picker кидает PlatformException("already_active") при повторном
  // вызове pickImage() пока первый ещё не завершился — случается при
  // быстром двойном тапе на кнопку выбора фото, необрабатываемо через
  // обычный try/catch вокруг await (всплывает как fatal).
  bool _isPickerActive = false;
  bool _isSpecialUser = false; // Флаг специального пользователя
  bool get isSpecialUser =>
      _isSpecialUser; // Геттер для проверки специального пользователя
  /// Новые фото: до «Saqlaş» только на телефоне, в слотах после серверных.
  /// ponytail: временные файлы image_picker, черновик их не хранит —
  /// убитое приложение фото теряет; копировать в UploadQueueStore, если
  /// это станет проблемой.
  /// [replaces] — id серверного фото, которое это заменяет: оно скрыто в
  /// форме и удаляется только после загрузки замены (см. [syncPhotos]).
  final List<({File file, int? replaces})> _newPhotos = [];
  int get newPhotoCount => _newPhotos.length;

  /// Фото добавлены или помечены на удаление, но не сохранены.
  bool get hasUnsavedPhotos =>
      _newPhotos.isNotEmpty || _imagesToDelete.isNotEmpty;

  File? getImageFile(int index) {
    final k = index - images.length;
    return k >= 0 && k < _newPhotos.length ? _newPhotos[k].file : null;
  }

  /// Слот, фото которого сейчас отправляется (во время «Saqlaş»).
  int? _uploadingIndex;
  bool isUploadingAt(int index) => _uploadingIndex == index;
  List<FruitArea> selectedDetails = [];
  TextEditingController tonnaController = TextEditingController();
  TextEditingController economicInefficientAreaController =
      TextEditingController();
  bool isLoading = true;

  /// Справочник мев; навы и пайвандтаги грузятся отдельно
  /// ([isLoadingFruitDetails]) и не блокируют выбор мевы.
  bool isLoading2 = false;
  bool isLoadingFruitDetails = false;
  String? fruitLoadError;
  String? varietyLoadError;

  /// Ошибка загрузки формы — только она заменяет форму экраном ошибки.
  String? loadError;

  /// Ошибка сохранения (валидация, GPS, сервер) — показывается тостом,
  /// форма с правками остаётся.
  String? errorMessage;

  /// Сохранено, но не полностью: ушло в офлайн-очередь, не удалились
  /// фото, не загрузился PDF или комментарий.
  String? saveWarning;

  /// Идёт GPS-фикс перед сохранением (до 5 с).
  bool isLocating = false;
  bool _finishing = false;
  bool get isBusy => isSaving || _finishing;
  // Имя поля (ключ бэка), к которому относится последняя ошибка сервера —
  // используется UI для подсветки конкретного инпута и автоскролла к
  // нему. Тот же паттерн, что и DetailVM.erroredField при create.
  String? erroredField;
  String? _fieldErrorMessage;

  /// Текст ошибки под полем [field], если последняя проверка упала на нём.
  String? errorFor(String field) =>
      erroredField == field ? _fieldErrorMessage : null;
  List<String> images = [];
  List<int> imageIds = [];
  // Удаление фото — только после сохранения, прошедшего GPS-проверку:
  // иначе снимки можно было бы удалять издалека, в обход проверки.
  final List<int> _imagesToDelete = [];
  late EditPlantationModel plantationModel;
  bool isSaving = false;
  late EditPlantationModel originalPlantationModel;
  FruitModel? selectedFruit;
  FruitVarietyModel? selectedFruitVariety;
  FruitRootstocksModel? selectedFruitRoot;
  List<FruitVarietyModel> fruitVerityList = [];
  List<FruitRootstocksModel> fruitRootList = [];

  // --- Missing state fields ---
  DateTime? _selectedDate;
  DateTime? _selectedDate2;
  DateTime? get selectedDate => _selectedDate;
  DateTime? get selectedDate2 => _selectedDate2;

  int? _selectedYerTuriMap;
  int? get selectedYerTuri => _selectedYerTuriMap;

  int? _selectedEnergy;
  int? get selectedEnergy => _selectedEnergy;

  // -------- Helpers: change detection for minimal PATCH --------

  Map<String, dynamic>? _currentTypesMap() {
    if (_selectedPlantationType == null) return null;
    final map = <String, dynamic>{
      "plantation_type": _selectedPlantationType,
    };
    if (_selectedPlantationType == 1) {
      map["type_choice"] = _selectedBogType;
      map["subtype"] = _selectedBogSubtype;
    } else if (_selectedPlantationType == 2) {
      map["type_choice"] = _selectedUzumType;
    } else if (_selectedPlantationType == 3) {
      map["type_choice"] = _selectedIssiqxonaType;
    }
    return map;
  }

  Map<String, dynamic>? _originalTypesMap() {
    final originalType = originalPlantationModel.types?.plantationType ??
        originalPlantationModel.plantationType;
    if (originalType == null) return null;
    final map = <String, dynamic>{
      "plantation_type": originalType,
    };
    if (originalType == 1) {
      map["type_choice"] = originalPlantationModel.types?.typeChoice;
      map["subtype"] = originalPlantationModel.types?.subtype;
    } else if (originalType == 2) {
      map["type_choice"] = originalPlantationModel.types?.typeChoice;
    } else if (originalType == 3) {
      map["type_choice"] = originalPlantationModel.types?.typeChoice;
    }
    return map;
  }

  List<Map<String, dynamic>> _currentInvestments(WidgetRef ref) {
    final list = <Map<String, dynamic>>[];
    // 1: Mahalliy
    final mah = ref.read(switchInvestmentMahhalliy)
        ? (int.tryParse(investmentMahhalliyAmount.text
                    .replaceAll(RegExp(r'[^0-9]'), ''))
                ?.toDouble() ??
            0.0)
        : 0.0;
    list.add({"invest_type": 1, "investment_amount": mah});
    // 2: Xorijiy
    final xor = ref.read(switchInvestmentXorjiy)
        ? (int.tryParse(investmentXorijiyAmount.text
                    .replaceAll(RegExp(r'[^0-9]'), ''))
                ?.toDouble() ??
            0.0)
        : 0.0;
    list.add({"invest_type": 2, "investment_amount": xor});
    return list;
  }

  List<Map<String, dynamic>> _currentTrellises(WidgetRef ref) {
    // Если общий переключатель выключен — ничего не отправляем
    if (!ref.read(switchTrellis)) return [];

    final List<Map<String, dynamic>> t = [];

    // Beton (type 2)
    if (ref.read(switchTrellisBeton)) {
      final betonArea = _num(trellisBetonInstalledArea) ?? 0.0;
      final betonCount = int.tryParse(trellisBetonCount.text) ?? 0;
      if (betonArea > 0 || betonCount > 0) {
        t.add({
          "trellis_type": 2,
          "trellis_installed_area": betonArea,
          "trellis_count": betonCount
        });
      }
    }

    // Temir (type 1)
    if (ref.read(switchTrellisTemir)) {
      final temirArea = _num(trellisTemirInstalledArea) ?? 0.0;
      final temirCount = int.tryParse(trellisTemirCount.text) ?? 0;
      if (temirArea > 0 || temirCount > 0) {
        t.add({
          "trellis_type": 1,
          "trellis_installed_area": temirArea,
          "trellis_count": temirCount
        });
      }
    }

    return t;
  }

  List<Map<String, dynamic>> _currentReservoirs(WidgetRef ref) {
    if (!ref.read(switchReservoirs)) return [];

    final List<Map<String, dynamic>> res = [];

    // Бетонные резервуары (тип 1) - может быть несколько элементов
    if (ref.read(switchReservoirsBeton)) {
      for (final controller in reservoirsBetonliVolumes) {
        final beton = _num(controller) ?? 0.0;
        if (beton > 0) {
          // Строка без округления — тот же формат, что шлёт create.
          res.add(
              {"reservoir_type": 1, "reservoir_volume": _plainNumber(beton)});
        }
      }
    }

    // Копламали резервуары (тип 2) - может быть несколько элементов
    if (ref.read(switchReservoirsQoplamali)) {
      for (final controller in reservoirsQoplamaliVolumes) {
        final qop = _num(controller) ?? 0.0;
        if (qop > 0) {
          res.add({"reservoir_type": 2, "reservoir_volume": _plainNumber(qop)});
        }
      }
    }

    return res;
  }

  /// Выключенный свитч — субсидий нет: [] удаляет их на сервере.
  List<Map<String, dynamic>> _currentSubsidies(WidgetRef ref) =>
      ref.read(switchSubsidiya)
          ? selectedEditSubsidy.map((e) => e.toJson()).toList()
          : [];

  List<Map<String, dynamic>> _currentFruitAreas() => selectedDetails
      .where((e) => e.fruit != null)
      .map((e) => e.toJson())
      .toList();

  @visibleForTesting
  Map<String, dynamic> buildPatchBodyForTest(WidgetRef ref) =>
      _buildPatchBody(ref);

  Map<String, dynamic> _buildPatchBody(WidgetRef ref) {
    final body = <String, dynamic>{};

    // garden_established_year
    final currentYear = gardenYear;
    if (_intChanged(
        currentYear, originalPlantationModel.gardenEstablishedYear)) {
      body["garden_established_year"] = currentYear;
    }

    // types
    final curTypes = _currentTypesMap();
    final origTypes = _originalTypesMap();
    if (jsonEncode(curTypes) != jsonEncode(origTypes)) {
      if (curTypes != null) body["types"] = curTypes;
    }

    // total_area — НЕ отправляем, вычисляется автоматически на бэкенде

    // empty_area — include only if actually changed. Пустое поле = 0 (так
    // его считает и «Umumiy maydon»): иначе очистку нельзя сохранить.
    final parsedEmpty = _num(emptyArea) ?? 0.0;
    if (_doubleChanged(parsedEmpty, originalPlantationModel.emptyArea ?? 0.0)) {
      body["empty_area"] = parsedEmpty;
    }

    // Полигоны открытой и непригодной земли (GA-32) — только при изменении:
    // пропущенный ключ бэк не трогает, [] удаляет. Бэк заменяет список
    // целиком — полигоны сверх первого (из веба) уходят как были.
    void polygonIfChanged(String key, List<Coordinate>? current,
        List<List<Coordinate>> original) {
      List<Map<String, dynamic>> plain(List<Coordinate> p) =>
          p.map((c) => c.toJson()).toList();
      final next = [
        if (current != null) plain(current),
        ...original.skip(1).map(plain),
      ];
      if (jsonEncode(next) == jsonEncode(original.map(plain).toList())) return;
      body[key] = next;
    }

    polygonIfChanged("empty_area_polygons", emptyAreaPolygon,
        originalPlantationModel.emptyAreaPolygons);
    polygonIfChanged("not_usable_area_polygons", notUsableAreaPolygon,
        originalPlantationModel.notUsableAreaPolygons);

    // Контур плантации — только если перерисовали (необязательно).
    if (contourChanged) {
      body["coordinates"] = [
        for (final c in plantationModel.coordinates ?? const <Coordinate>[])
          c.toJson()
      ];
    }

    // land_type
    if (_selectedYerTuriMap != null) {
      body["land_type"] = _selectedYerTuriMap;
    }

    // fertility_score. 0 — на сервере пусто и слайдер не трогали (setter
    // держит 1–100): ключ не шлём, иначе повтор тела из офлайн-очереди
    // затёр бы правку с веба.
    if (unumdorlikValue != 0) body["fertility_score"] = unumdorlikValue;

    // not_usable_area — include only if actually changed (treat 1.0 == 1)
    final parsedNotUsable = _num(notUsableArea);
    if (_doubleChanged(
        parsedNotUsable, originalPlantationModel.notUsableArea)) {
      if (parsedNotUsable != null) {
        body["not_usable_area"] = parsedNotUsable;
      }
    }

    // deal_number / resolution_number — include only if actually changed.
    // deal_file/resolution_file are not sent here: mobile-update accepts
    // JSON only, no multipart, and no separate upload endpoint exists yet
    // for those files.
    if (_stringChanged(
        dealNumberController.text, originalPlantationModel.dealNumber)) {
      body["deal_number"] = dealNumberController.text.trim();
    }
    if (_stringChanged(resolutionNumberController.text,
        originalPlantationModel.resolutionNumber)) {
      body["resolution_number"] = resolutionNumberController.text.trim();
    }
    final dealDateStr =
        dealDate != null ? DateFormat('yyyy-MM-dd').format(dealDate!) : null;
    if (_stringChanged(dealDateStr, originalPlantationModel.dealDate)) {
      body["deal_date"] = dealDateStr;
    }
    final resolutionDateStr = resolutionDate != null
        ? DateFormat('yyyy-MM-dd').format(resolutionDate!)
        : null;
    if (_stringChanged(
        resolutionDateStr, originalPlantationModel.resolutionDate)) {
      body["resolution_date"] = resolutionDateStr;
    }

    // is_fertile
    body["is_fertile"] = ref.read(switchIsFertile);

    // investments
    final curInv = _currentInvestments(ref);
    body["investments"] = curInv;

    // irrigation
    final curIrrArea =
        ref.read(switchTomchi) ? (_num(irrigationAreaController) ?? 0.0) : 0.0;
    body["irrigation_area"] = curIrrArea;

    final curIrrCount = ref.read(switchTomchi)
        ? (int.tryParse(irrigationSystemsCount.text) ?? 0)
        : 0;
    body["irrigation_systems_count"] = curIrrCount;

    // trellises — как reservoirs: при выключенном свитче [] удаляет
    // шпалеры на сервере (пропущенный ключ оставлял бы старые).
    final curTrellis = _currentTrellises(ref);
    final origTrellis = [
      for (final t in originalPlantationModel.trellises ?? <Trellise>[])
        if ((t.trellisInstalledArea ?? 0) > 0 || (t.trellisCount ?? 0) > 0)
          {
            "trellis_type": t.trellisType,
            "trellis_installed_area": t.trellisInstalledArea ?? 0.0,
            "trellis_count": t.trellisCount ?? 0,
          }
    ];
    String key(List<Map<String, dynamic>> l) => jsonEncode(l.toList()
      ..sort((a, b) =>
          (a["trellis_type"] as int? ?? 0) - (b["trellis_type"] as int? ?? 0)));
    if (ref.read(switchTrellis) || key(curTrellis) != key(origTrellis)) {
      body["trellises"] = curTrellis;
    }

    // reservoirs - всегда отправляем текущее состояние
    final curRes = _currentReservoirs(ref);
    final origRes = (originalPlantationModel.reservoirs ?? [])
        .map((r) => {
              "reservoir_type": r.reservoirType,
              "reservoir_volume": _plainNumber(r.reservoirVolume is num
                  ? r.reservoirVolume as num
                  : double.tryParse('${r.reservoirVolume}')),
            })
        .toList();

    // Отправляем резервуары, если:
    // 1. Переключатель включен (даже если список пустой - для очистки на сервере)
    // 2. Или текущие резервуары отличаются от оригинальных
    final reservoirsChanged = jsonEncode(curRes) != jsonEncode(origRes);
    if (ref.read(switchReservoirs) || reservoirsChanged) {
      body["reservoirs"] = curRes;
    }

    // kontur numbers
    if (konturNumbers.isNotEmpty) {
      body["kontur_number"] = konturNumbers;
    }

    // subsidies
    final curSubs = _currentSubsidies(ref);
    body["subsidies"] = curSubs;

    // fruit_areas
    final curFruit = _currentFruitAreas();
    if (curFruit.isNotEmpty) {
      body["fruit_areas"] = curFruit;
    }

    return body;
  }

  bool _intChanged(int? a, int? b) => a != b;
  bool _doubleChanged(double? a, double? b) {
    if (a == null && b == null) return false;
    if (a == null || b == null) return true;
    return (a - b).abs() > 1e-9;
  }

  bool _stringChanged(String? a, String? b) =>
      (a?.trim().isEmpty ?? true ? null : a?.trim()) !=
      (b?.trim().isEmpty ?? true ? null : b?.trim());

  bool _isLoadingDetail = false;

  Future<void> getPlantationDetail(WidgetRef ref, int id) async {
    // Предотвращаем повторную загрузку, если уже идет загрузка
    if (_isLoadingDetail) {
      debugPrint(
          '[edit] getPlantationDetail: Already loading, skipping duplicate call');
      return;
    }

    _isLoadingDetail = true;
    loadError = null;
    _clearErroredField();
    _loadedState = null;
    isLoading = true;
    notifyListeners();
    try {
      final data = await _appRepositoryImpl.getPlantationDetail(id: id);
      if (data != null) {
        final jsonData = jsonDecode(data);
        plantationModel = EditPlantationModel.fromJson(jsonData);
        originalPlantationModel = EditPlantationModel.fromJson(jsonData);
        unumdorlikValue = plantationModel.fertilityScore?.toDouble() ?? 0;
        // Сброс полей, которые ниже заполняются не всегда: иначе после
        // «Bekor qilish» остатки черновика попадут в базовый снимок.
        commentsController.clear();
        _selectedDate = null;
        _selectedBogType = null;
        _selectedBogSubtype = null;
        _selectedUzumType = null;
        _selectedIssiqxonaType = null;

        // Логируем для отладки
        debugPrint(
            '[edit] getPlantationDetail: totalArea=${plantationModel.totalArea}');
        // Prefill core fields (format 2.0 -> 2, keep decimals like 2.02)
        notUsableArea.text = _displayNumber(plantationModel.notUsableArea);
        emptyArea.text = _displayNumber(plantationModel.emptyArea);
        _loadSubAreas();
        dealNumberController.text = plantationModel.dealNumber ?? '';
        resolutionNumberController.text =
            plantationModel.resolutionNumber ?? '';
        dealDate = plantationModel.dealDate != null
            ? DateTime.tryParse(plantationModel.dealDate!)
            : null;
        resolutionDate = plantationModel.resolutionDate != null
            ? DateTime.tryParse(plantationModel.resolutionDate!)
            : null;
        selectedDetails = plantationModel.fruitAreas ?? [];
        // Бэк иногда возвращает "fruit"/"variety"/"rootstock" как имя-строку
        // вместо id или {id,name}-объекта (напр. "fruit": "Olcha") —
        // FruitArea.fromJson тогда не может распарсить id, оставляет null.
        // Нетронутый юзером fruit_area с fruit==null молча выпадал из PATCH
        // на _currentFruitAreas() (.where((e) => e.fruit != null)), из-за
        // чего уже сохранённый фрукт пропадал при следующем сохранении,
        // если юзер добавлял только новый и не трогал старый. Ждём резолв
        // здесь (не unawaited) — иначе юзер может нажать "Сохранить"
        // раньше, чем id доподставится, и получить тот же баг заново.
        await _resolveUnresolvedFruitAreas();
        _imagesToDelete.clear();
        _newPhotos.clear();
        // Фото и их id — из того же ответа, без второго GET.
        applyImages(plantationModel, jsonData);
        // Prefill year
        if (plantationModel.gardenEstablishedYear != null) {
          _selectedDate = DateTime(plantationModel.gardenEstablishedYear!);
        }
        // Prefill types
        _selectedPlantationType = plantationModel.types?.plantationType ??
            plantationModel.plantationType;
        if (_selectedPlantationType == 1) {
          _selectedBogType = plantationModel.types?.typeChoice;
          _selectedBogSubtype = plantationModel.types?.subtype;
        } else if (_selectedPlantationType == 2) {
          _selectedUzumType = plantationModel.types?.typeChoice;
        } else if (_selectedPlantationType == 3) {
          _selectedIssiqxonaType = plantationModel.types?.typeChoice;
        }
        // Prefill land type
        _selectedYerTuriMap = plantationModel.landType;

        // Fertility
        ref.read(switchIsFertile.notifier).state =
            plantationModel.isFertile ?? false;

        // Prefill investments switches and amounts
        double mah = 0.0;
        double xor = 0.0;
        for (final inv in plantationModel.investments ?? []) {
          if (inv.investType == 1) {
            final v = inv.investmentAmount;
            if (v != null) {
              mah = (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0.0;
            }
          } else if (inv.investType == 2) {
            final v = inv.investmentAmount;
            if (v != null) {
              xor = (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0.0;
            }
          }
        }
        ref.read(switchInvestmentMahhalliy.notifier).state = mah > 0;
        ref.read(switchInvestmentXorjiy.notifier).state = xor > 0;
        investmentMahhalliyAmount.text = mah > 0
            ? ThousandsSeparatorInputFormatter.formatDigits(
                mah.toStringAsFixed(0))
            : '';
        investmentXorijiyAmount.text = xor > 0
            ? ThousandsSeparatorInputFormatter.formatDigits(
                xor.toStringAsFixed(0))
            : '';

        // Prefill irrigation (Tomchi)
        final hasIrr = (plantationModel.irrigationArea != null &&
                plantationModel.irrigationArea! > 0) ||
            (plantationModel.irrigationSystemsCount != null &&
                plantationModel.irrigationSystemsCount! > 0);
        ref.read(switchTomchi.notifier).state = hasIrr;
        // Пустое поле вместо «0.0»: ноль с сервера = «не заполнено».
        irrigationAreaController.text =
            _positiveOrEmpty(plantationModel.irrigationArea);
        irrigationSystemsCount.text =
            _positiveOrEmpty(plantationModel.irrigationSystemsCount);

        // Prefill trellises
        bool hasAnyTrellis = false;
        ref.read(switchTrellisBeton.notifier).state = false;
        ref.read(switchTrellisTemir.notifier).state = false;
        trellisBetonInstalledArea.clear();
        trellisBetonCount.clear();
        trellisTemirInstalledArea.clear();
        trellisTemirCount.clear();
        for (final tr in plantationModel.trellises ?? []) {
          final type = tr.trellisType;
          final area = tr.trellisInstalledArea ?? 0.0;
          final count = tr.trellisCount ?? 0;
          if (type == 2 && (area > 0 || count > 0)) {
            hasAnyTrellis = true;
            ref.read(switchTrellisBeton.notifier).state = true;
            trellisBetonInstalledArea.text = _positiveOrEmpty(area);
            trellisBetonCount.text = _positiveOrEmpty(count);
          } else if (type == 1 && (area > 0 || count > 0)) {
            hasAnyTrellis = true;
            ref.read(switchTrellisTemir.notifier).state = true;
            trellisTemirInstalledArea.text = _positiveOrEmpty(area);
            trellisTemirCount.text = _positiveOrEmpty(count);
          }
        }
        ref.read(switchTrellis.notifier).state = hasAnyTrellis;

        // Prefill reservoirs - загружаем все резервуары каждого типа
        for (final c in [
          ...reservoirsBetonliVolumes,
          ...reservoirsQoplamaliVolumes
        ]) {
          if (c != reservoirsBetonliVolume && c != reservoirsQoplamaliVolume) {
            c.dispose();
          }
        }
        reservoirsBetonliVolumes.clear();
        reservoirsQoplamaliVolumes.clear();
        reservoirsBetonliVolume.clear();
        reservoirsQoplamaliVolume.clear();

        // Группируем резервуары по типам
        final List<double> betonVolumes = [];
        final List<double> qopVolumes = [];

        for (final r in plantationModel.reservoirs ?? []) {
          if (r.reservoirType == 1) {
            final v = r.reservoirVolume;
            if (v != null) {
              final vol =
                  (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0.0;
              if (vol > 0) betonVolumes.add(vol);
            }
          } else if (r.reservoirType == 2) {
            final v = r.reservoirVolume;
            if (v != null) {
              final vol =
                  (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0.0;
              if (vol > 0) qopVolumes.add(vol);
            }
          }
        }

        // Заполняем списки контроллеров
        if (betonVolumes.isEmpty) {
          reservoirsBetonliVolumes.add(reservoirsBetonliVolume);
        } else {
          for (int i = 0; i < betonVolumes.length; i++) {
            if (i == 0) {
              reservoirsBetonliVolume.text = _displayNumber(betonVolumes[i]);
              reservoirsBetonliVolumes.add(reservoirsBetonliVolume);
            } else {
              final controller =
                  TextEditingController(text: _displayNumber(betonVolumes[i]));
              reservoirsBetonliVolumes.add(controller);
            }
          }
        }

        if (qopVolumes.isEmpty) {
          reservoirsQoplamaliVolumes.add(reservoirsQoplamaliVolume);
        } else {
          for (int i = 0; i < qopVolumes.length; i++) {
            if (i == 0) {
              reservoirsQoplamaliVolume.text = _displayNumber(qopVolumes[i]);
              reservoirsQoplamaliVolumes.add(reservoirsQoplamaliVolume);
            } else {
              final controller =
                  TextEditingController(text: _displayNumber(qopVolumes[i]));
              reservoirsQoplamaliVolumes.add(controller);
            }
          }
        }

        ref.read(switchReservoirsBeton.notifier).state =
            betonVolumes.isNotEmpty;
        ref.read(switchReservoirsQoplamali.notifier).state =
            qopVolumes.isNotEmpty;
        ref.read(switchReservoirs.notifier).state =
            (betonVolumes.isNotEmpty || qopVolumes.isNotEmpty);

        // Prefill subsidies
        selectedEditSubsidy = (plantationModel.subsidies ?? []).toList();
        ref.read(switchSubsidiya.notifier).state =
            selectedEditSubsidy.isNotEmpty;

        // Prefill kontur numbers
        try {
          final imgs = (jsonData is Map<String, dynamic>)
              ? jsonData['kontur_number']
              : null;
          konturNumbers = [];
          if (imgs is List) {
            for (final e in imgs) {
              final v = e?.toString();
              if (v != null && v.isNotEmpty) konturNumbers.add(v);
            }
          }
        } catch (e) {
          debugPrint('⚠️ EditVM.loadDetail: konturNumbers parse error: $e');
        }
        _loadedState = jsonEncode(_formState(ref));
      } else {
        loadError = "Maʼlumotni olişda xatolik";
      }
    } catch (e) {
      debugPrint('[edit] getPlantationDetail failed: $e');
      loadError = isNetworkError(e)
          ? AppStrings.networkError
          : "Maʼlumotni olişda xatolik";
    } finally {
      _isLoadingDetail = false;
      isLoading = false;
      notifyListeners();
    }
  }

  /// Валидация формы; заодно запоминает поле с ошибкой в [erroredField],
  /// чтобы экран подсветил его и прокрутил к нему.
  String? validateFields(WidgetRef ref) {
    // Набранный, но не добавленный кнопкой контур тоже учитываем.
    if (konturInputController.text.trim().isNotEmpty) addKonturNumber();
    return _report(_validateFields(ref));
  }

  String? validateRemoteFields(WidgetRef ref) {
    if (konturInputController.text.trim().isNotEmpty) addKonturNumber();
    return _report(_validateRemoteFields(ref));
  }

  String? _report((String, String)? error) {
    erroredField = error?.$1;
    _fieldErrorMessage = error?.$2;
    notifyListeners();
    return error?.$2;
  }

  void _clearErroredField() {
    erroredField = null;
    _fieldErrorMessage = null;
  }

  /// Ввод в любое поле снимает подсветку ошибки.
  void onFieldChanged([String? _]) {
    if (erroredField == null) return;
    _clearErroredField();
    notifyListeners();
  }

  /// Поле площади: ещё и пересчёт «Umumiy maydon».
  void onAreaChanged([String? _]) {
    _clearErroredField();
    notifyListeners();
  }

  /// Ввод в поле, подсвеченное ошибкой, снимает подсветку.
  void clearErrorFor(String field) {
    if (erroredField != field) return;
    _clearErroredField();
    notifyListeners();
  }

  /// Ключ ошибки бэка → ключ поля формы (остальные совпадают).
  /// Ключи участков приходят с индексом (`fruit_areas[1]`) — индекс
  /// отбрасываем, подсвечивается поле вида участка (GA-32).
  @visibleForTesting
  static String? formFieldKey(String? key) =>
      switch (key?.replaceFirst(RegExp(r'\[\d+\].*$'), '')) {
        'types' => 'plantation_type',
        'trellises' => 'trellis',
        'empty_area_polygons' => 'empty_area',
        'not_usable_area_polygons' => 'not_usable_area',
        final base => base,
      };

  (String, String)? _validateInvestments(WidgetRef ref) {
    final mahOn = ref.read(switchInvestmentMahhalliy);
    final xorOn = ref.read(switchInvestmentXorjiy);
    int amount(TextEditingController c) =>
        int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (!mahOn && !xorOn) {
      return (
        'investments',
        "Investitsiya turini tanlang: xorijiy yoki mahalliy (kamida bittasi)"
      );
    }
    if (xorOn && amount(investmentXorijiyAmount) <= 0) {
      return ('investment_xorijiy', "Xorijiy investitsiya miqdorini kiriting");
    }
    if (mahOn && amount(investmentMahhalliyAmount) <= 0) {
      return (
        'investment_mahalliy',
        "Mahalliy investitsiya miqdorini kiriting"
      );
    }
    return null;
  }

  bool _positive(TextEditingController c) => (_num(c) ?? 0) > 0;

  (String, String)? _validateFields(WidgetRef ref) {
    // 1) Bog`ning barpo etilgan vaqti
    if (_selectedDate == null &&
        originalPlantationModel.gardenEstablishedYear == null) {
      return ('garden_established_year', "Boğ barpo etilgan yilni tanlang");
    }
    // 2) Plantatsiya turi
    if (_selectedPlantationType == null) {
      return ('plantation_type', "Plantatsiya turini tanlang");
    }
    // 2.1) Majburiy quyi turlar
    if (_selectedPlantationType == 1) {
      if (_selectedBogType == null) {
        return ('type_choice', "Boğ turini tanlang");
      }
      if (_selectedBogType == 1 && _selectedBogSubtype == null) {
        return ('subtype', "Intensiv boğ turini tanlang");
      }
    } else if (_selectedPlantationType == 2) {
      if (_selectedUzumType == null) {
        return ('type_choice', "Uzumzor turini tanlang");
      }
    } else if (_selectedPlantationType == 3) {
      if (_selectedIssiqxonaType == null) {
        return ('type_choice', "Issiqxona turini tanlang");
      }
    }
    // 4) Yer turi
    if (_selectedYerTuriMap == null) {
      return ('land_type', "Yer turini tanlang");
    }
    // 5) Foydalanishga yaroqsiz maydon
    if (notUsableArea.text.trim().isEmpty) {
      return (
        'not_usable_area',
        "Foydalanişga yaroqsiz maydonni kiriting (bölmasa 0)"
      );
    }
    if (_num(notUsableArea) == null) {
      return ('not_usable_area', AppStrings.errorNotUsableAreaInvalid);
    }
    if (_num(notUsableArea)! < 0) {
      return ('not_usable_area', "Maydon manfiy bölişi mumkin emas");
    }
    if (emptyArea.text.trim().isEmpty) {
      return ('empty_area', "Oçiq maydonni kiriting (bölmasa 0)");
    }
    if (_num(emptyArea) == null) {
      return ('empty_area', AppStrings.errorEmptyAreaInvalid);
    }
    if (_num(emptyArea)! < 0) {
      return ('empty_area', "Maydon manfiy bölişi mumkin emas");
    }
    final subAreasError = validateAllSubAreas();
    if (subAreasError != null) return subAreasError;
    // 6) Shartnoma/qaror
    final dealResolutionError = _validateDealResolutionGroups();
    if (dealResolutionError != null) return dealResolutionError;
    // 7) Kontur raqami (majburiy kamida bittasi)
    if (konturNumbers.isEmpty) {
      return ('kontur_number', "Kamida bitta kontur raqamini qöşing");
    }
    // 8) Инвестиции: хотя бы одна
    final investmentsError = _validateInvestments(ref);
    if (investmentsError != null) return investmentsError;
    // 9) Включённые блоки: пустое или неверное число не превращаем молча в 0.
    if (ref.read(switchTomchi)) {
      if (!_positive(irrigationAreaController)) {
        return ('irrigation_area', "Tomçilab suğoriladigan maydonni kiriting");
      }
      if ((int.tryParse(irrigationSystemsCount.text.trim()) ?? 0) <= 0) {
        return (
          'irrigation_systems_count',
          "Tomçilab suğoriş tizimlari sonini kiriting"
        );
      }
    }
    final subsidiesError = _validateSubsidies(ref);
    if (subsidiesError != null) return subsidiesError;
    if (ref.read(switchTrellis)) {
      final temir = ref.read(switchTrellisTemir);
      final beton = ref.read(switchTrellisBeton);
      if (!temir && !beton) {
        return ('trellis', "Şpaller turini tanlang: temir yoki beton");
      }
      for (final (on, name, area, count) in [
        (temir, 'temir', trellisTemirInstalledArea, trellisTemirCount),
        (beton, 'beton', trellisBetonInstalledArea, trellisBetonCount),
      ]) {
        if (!on) continue;
        final label = name == 'temir' ? "Temir" : "Beton";
        if (!_positive(area)) {
          return ('trellis_${name}_area', "$label şpaller maydonini kiriting");
        }
        if ((int.tryParse(count.text.trim()) ?? 0) <= 0) {
          return ('trellis_${name}_count', "$label şpaller sonini kiriting");
        }
      }
    }
    if (ref.read(switchReservoirs)) {
      final beton = ref.read(switchReservoirsBeton);
      final qoplamali = ref.read(switchReservoirsQoplamali);
      if (!beton && !qoplamali) {
        return (
          'reservoirs',
          "Suv havzasi turini tanlang: betonli yoki qoplamali"
        );
      }
      for (final (on, name, label, list) in [
        (beton, 'beton', "Betonli", reservoirsBetonliVolumes),
        (qoplamali, 'qoplamali', "Qoplamali", reservoirsQoplamaliVolumes),
      ]) {
        if (!on) continue;
        for (var i = 0; i < list.length; i++) {
          if (!_positive(list[i])) {
            return (
              'reservoir_${name}_$i',
              "$label suv havzasi hajmini kiriting"
            );
          }
        }
      }
    }
    // 10) Meva maydonlari
    if (selectedDetails.isEmpty) {
      return ('fruit_areas', "Kamida bitta meva maydonini qöşing");
    }
    final garden = gardenYear;
    if (_fruitBeforeGarden(garden) != null) {
      return (
        'fruit_areas',
        "Meva ekilgan sana boğ barpo etilgan yildan ($garden) oldin bölişi mumkin emas"
      );
    }
    // Минимум фото — как в create: оставшиеся серверные + новые.
    final minPhotos = calculateMinimumPhotosRequired(ref);
    final photos = images.length + _newPhotos.length;
    if (photos < minPhotos) {
      return (
        'images',
        'Kamida $minPhotos ta rasm yuklang ($photos/$minPhotos)'
      );
    }

    // 11) Проверка разницы между площадью полигона (chegaraArea) и общей площадью плантации (не более 15%)
    final polygonArea =
        plantationModel.chegaraArea ?? originalPlantationModel.chegaraArea;
    if (polygonArea != null && polygonArea > 0) {
      final totalArea = getTotalArea(ref);
      if (totalArea > 0) {
        // Вычисляем разницу в процентах
        final difference =
            ((polygonArea - totalArea).abs() / polygonArea) * 100;
        debugPrint(
            '[edit] validateFields: polygonArea (chegaraArea) = $polygonArea, totalArea = $totalArea, difference = ${difference.toStringAsFixed(2)}%');

        if (difference > 15.0) {
          return (
            'total_area',
            'Poligon maydoni va kiritilgan maydon örtasidagi farq 15% dan oşib ketdi. Farq: ${difference.toStringAsFixed(1).replaceAll('.', ',')}%. Iltimos, maʼlumotlarni tekşiring'
          );
        }
      }
    }

    return null;
  }

  (String, String)? _validateSubsidies(WidgetRef ref) {
    if (ref.read(switchSubsidiya) && selectedEditSubsidy.isEmpty) {
      return ('subsidies', "Kamida bitta subsidiya qöşing");
    }
    // Год сада могли поменять после добавления субсидий (как в create).
    final garden = gardenYear;
    if (ref.read(switchSubsidiya) &&
        selectedEditSubsidy.any((s) => yearBeforeGarden(s.year, garden))) {
      return (
        'subsidies',
        "Subsidiya yili boğ barpo etilgan yildan ($garden) oldin bölişi mumkin emas"
      );
    }
    return null;
  }

  /// Shartnoma/qaror: raqam, sana, fayl — uchtasi bir guruh. Birortasi
  /// to'ldirilgan bo'lsa, qolgan ikkitasi ham majburiy. Fayl serverda bo'lishi
  /// yoki saqlashda yuklash uchun tanlangan bo'lishi kerak. Umumiy
  /// validateFields() va validateRemoteFields() uchun bitta joyda.
  (String, String)? _validateDealResolutionGroups() {
    final dealNumberFilled = dealNumberController.text.trim().isNotEmpty;
    final dealDateFilled = dealDate != null;
    final dealFileFilled =
        plantationModel.dealFile != null || dealFilePath != null;
    if (dealNumberFilled || dealDateFilled || dealFileFilled) {
      if (!dealNumberFilled) {
        return ('deal_number', "Şartnoma raqamini kiriting");
      }
      if (!dealDateFilled) return ('deal_date', "Şartnoma sanasini tanlang");
      if (!dealFileFilled) return ('deal_file', "Şartnoma faylini tanlang");
    }

    final resolutionNumberFilled =
        resolutionNumberController.text.trim().isNotEmpty;
    final resolutionDateFilled = resolutionDate != null;
    final resolutionFileFilled =
        plantationModel.resolutionFile != null || resolutionFilePath != null;
    if (resolutionNumberFilled ||
        resolutionDateFilled ||
        resolutionFileFilled) {
      if (!resolutionNumberFilled) {
        return ('resolution_number', "Qaror raqamini kiriting");
      }
      if (!resolutionDateFilled) {
        return ('resolution_date', "Qaror sanasini tanlang");
      }
      if (!resolutionFileFilled) {
        return ('resolution_file', "Qaror faylini tanlang");
      }
    }
    return null;
  }

  /// Валидация для EditRemotePage — только административные поля (см.
  /// docs/superpowers/specs/2026-08-13-remote-edit-design.md). Физические
  /// проверки (тип земли, площадь, состав насаждений, фото, polygon%) сюда
  /// намеренно не входят — этих полей просто нет в дереве remote-экрана.
  (String, String)? _validateRemoteFields(WidgetRef ref) {
    // Мевы здесь не правятся — ошибка на годе сада, который сдвинули.
    final garden = gardenYear;
    final planted = garden == originalPlantationModel.gardenEstablishedYear
        ? null
        : _fruitBeforeGarden(garden);
    if (planted != null) {
      return (
        'garden_established_year',
        "Boğ barpo etilgan yil meva ekilgan yildan ($planted) keyin bölişi mumkin emas"
      );
    }
    return _validateDealResolutionGroups() ??
        (konturNumbers.isEmpty
            ? ('kontur_number', "Kamida bitta kontur raqamini qöşing")
            : null) ??
        _validateInvestments(ref) ??
        _validateSubsidies(ref);
  }

  int calculateMinimumPhotosRequired(WidgetRef ref) => minPhotosRequired(
        fruits: selectedDetails.length,
        lalmi: _selectedYerTuriMap == 1,
        emptyArea: _num(emptyArea) ?? 0.0,
        drip: ref.read(switchTomchi),
        trellis: ref.read(switchTrellis),
        reservoir: ref.read(switchReservoirs),
      );

  /// Самый ранний год посадки раньше года сада; null — таких нет.
  /// Iqtisodiy samarasiz не сверяем: их planted_year заполняет бэк, create
  /// их тоже не проверяет.
  int? _fruitBeforeGarden(int? garden) => selectedDetails
      .where((d) =>
          d.iqtisodiysamarasiz != true &&
          yearBeforeGarden(d.plantedYear, garden))
      .map((d) => d.plantedYear!)
      .fold<int?>(null, (m, y) => m == null || y < m ? y : m);

  /// Год сада: выбранный в форме, иначе серверный.
  int? get gardenYear =>
      _selectedDate?.year ?? originalPlantationModel.gardenEstablishedYear;

  /// Почему не удалось получить GPS-точку — текст ошибки сохранения.
  String? _locationProblem;

  /// Разрешение на геолокацию запрещено навсегда — экран предлагает
  /// открыть настройки приложения.
  bool locationDeniedForever = false;

  /// GPS выключен в системе — экран предлагает включить.
  bool locationServiceOff = false;

  /// Joyida-правка открывается только у плантации: та же проверка, что при
  /// сохранении. Пока не пройдена, форма закрыта; null — можно править.
  String? onSiteError;
  bool onSiteChecked = false;
  bool get onSiteReady => onSiteChecked && onSiteError == null;

  Future<void> checkOnSite() async {
    onSiteChecked = false;
    onSiteError = null;
    notifyListeners();
    onSiteError = await _checkLocationLimit(await _currentUserLocation());
    onSiteChecked = true;
    notifyListeners();
  }

  /// Текущая GPS-точка для user_location. null — нет разрешения или не
  /// удалось получить за отведённое время (причина — в [_locationProblem]).
  Future<Map<String, double>?> _currentUserLocation() async {
    _locationProblem = null;
    locationDeniedForever = false;
    locationServiceOff = false;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        locationServiceOff = true;
        _locationProblem =
            "GPS öçirilgan. Joylaşuvni yoqing va qayta urinib köring";
        return null;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        locationDeniedForever = true;
        _locationProblem = "Joylaşuvga ruxsat berilmagan. Ilova "
            "sozlamalarida ruxsat bering";
        return null;
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        _locationProblem = "Joylaşuvga ruxsat bering va qayta urinib köring";
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          // 5с на холодный GPS-фикс в поле не хватало (как в хотфиксе 4.2.5).
          timeLimit: Duration(seconds: 15),
        ),
      );
      // Mock location (Developer Options / fake GPS ilova) — soxta
      // koordinata, limit_km tekshiruvi uni haqiqiy deb qabul qilmasin.
      if (pos.isMocked) {
        _locationProblem = "Soxta joylaşuv aniqlandi. Haqiqiy GPS bilan "
            "qayta urinib köring";
        return null;
      }
      return {"latitude": pos.latitude, "longitude": pos.longitude};
    } catch (e) {
      debugPrint('EditVM: user_location unavailable: $e');
      return null;
    }
  }

  /// Проверяет, что редактирующий физически находится внутри полигона
  /// плантации либо в радиусе limit_km от неё — та же логика, что уже
  /// применяется при создании (create_map_page_vm.dart, через общий
  /// GeoUtils). При редактировании полигон не перерисовывается, так что
  /// сверяем текущий GPS с уже сохранёнными координатами плантации.
  ///
  /// Принимает уже полученную точку (см. [_currentUserLocation]) вместо
  /// того чтобы запрашивать GPS ещё раз — иначе каждое сохранение ждало бы
  /// два отдельных GPS-фикса подряд (до 5с каждый).
  ///
  /// Возвращает сообщение об ошибке, если далеко или локацию не удалось
  /// получить (fail-closed: без подтверждённого GPS сохранение блокируем,
  /// иначе проверку можно обойти просто выключив геолокацию); null — если
  /// можно сохранять.
  Future<String?> _checkLocationLimit(Map<String, double>? userLoc) async {
    // GPS-фикс нужен и без полигона: иначе плантация без координат
    // правилась бы joyida без какой-либо привязки к месту (user_location
    // тогда тоже уходит, бэк может проверить сам).
    if (userLoc == null) {
      return _locationProblem ??
          "Joylaşuvni aniqlab bölmadi. GPS yoqilganligini tekşiring va "
              "qayta urinib köring";
    }

    final polygon = (originalPlantationModel.coordinates ?? [])
        .where((p) => p.latitude != null && p.longitude != null)
        .map((p) => (p.latitude!, p.longitude!))
        .toList();
    if (polygon.length < 3) return null;

    final lat = userLoc["latitude"]!;
    final lng = userLoc["longitude"]!;

    if (GeoUtils.isPointInPolygon(lat, lng, polygon)) return null;

    final minDistance = GeoUtils.minDistanceToPolygon(lat, lng, polygon);

    final limitKm =
        await AppStorage.$readDouble(key: StorageKey.limitKm) ?? 1.0;
    final limitMeters = limitKm * 1000;

    if (minDistance > limitMeters) {
      final limitLabel = limitKm.truncateToDouble() == limitKm
          ? limitKm.toStringAsFixed(0)
          : limitKm.toStringAsFixed(1);
      return "Siz plantatsiyaning $limitLabel km radiusida emassiz. Tahrirlaş uçun yaqinroq boring";
    }
    return null;
  }

  /// Сохранение ушло в офлайн-очередь: фото, PDF и комментарий не отправлялись.
  bool _lastSaveQueued = false;

  static const _queuedNotice = "Tarmoq yöq — özgarişlar navbatga qöyildi, "
      "ulaniş tiklanganda avtomatik yuboriladi.";

  /// PATCH формы. [checkLocation] — joyida-экран: один GPS-фикс идёт и на
  /// проверку радиуса (fail-closed), и в user_location. Remote-экран
  /// (docs/superpowers/specs/2026-08-13-remote-edit-design.md) шлёт без GPS:
  /// физических полей в его дереве нет, менять их там нечем.
  Future<bool> _patchPlantation(WidgetRef ref, int id,
      {required bool checkLocation}) async {
    if (isSaving) return false;
    errorMessage = null;
    _clearErroredField();
    saveWarning = null;
    _lastSaveQueued = false;
    isSaving = true;
    notifyListeners();
    try {
      Map<String, double>? userLoc;
      if (checkLocation) {
        isLocating = true;
        notifyListeners();
        try {
          userLoc = await _currentUserLocation();
        } finally {
          isLocating = false;
          notifyListeners();
        }
        final locationError = await _checkLocationLimit(userLoc);
        if (locationError != null) {
          errorMessage = locationError;
          return false;
        }
      }

      final body = _buildPatchBody(ref);
      if (kDebugMode) debugPrint('[edit] PATCH body => ${jsonEncode(body)}');
      if (body.isEmpty) return true;
      if (userLoc != null) body["user_location"] = userLoc;

      // Нет сети — кладём уже собранный (и прошедший geo-проверку) body в
      // офлайн-очередь; GPS повторно не запрашивается.
      if (!await NetworkUtils.hasInternetConnection()) {
        return await _enqueueEdit(ref, id, body, userLoc);
      }

      final ApiResponse response;
      try {
        response = await _appRepositoryImpl.editPlantation(id: id, body: body);
      } catch (e) {
        // Обрыв сети посреди PATCH репозиторий бросает исключением — не
        // теряем body, ставим в очередь.
        if (isNetworkError(e)) return await _enqueueEdit(ref, id, body, userLoc);
        rethrow;
      }
      final code = response.statusCode;
      if (code == 200 || code == 201) return true;
      if (code == 401 || code == 403) {
        errorMessage = code == 401
            ? "Sessiya tugadi. Qayta kiring"
            : "Sizga ruxsat berilmagan";
        return false;
      }
      if (code >= 500) {
        errorMessage = "Serverda xatolik yuz berdi. Keyinroq qayta urinib "
            "köring";
        return false;
      }
      debugPrint('[edit] Error response data: ${response.data}');
      final message = ApiErrorParser.parse(response.data);
      errorMessage = message.trimLeft().startsWith('<')
          ? ApiErrorParser.fallbackMessage
          : message;
      erroredField = formFieldKey(ApiErrorParser.parseFieldName(response.data));
      // Без текста errorFor() вернёт null и поле не покраснеет.
      if (erroredField != null) _fieldErrorMessage = errorMessage;
      return false;
    } catch (e) {
      debugPrint('[edit] save failed: $e');
      errorMessage = "Saqlaşda xatolik yuz berdi. Qayta urinib köring";
      return false;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> _enqueueEdit(WidgetRef ref, int id, Map<String, dynamic> body,
      Map<String, double>? userLoc) async {
    try {
      await ref.read(uploadQueueServiceProvider).enqueueEdit(
            plantationId: id,
            // EditPlantationModel не хранит farmerId — поле нужно только
            // для отображения в QueueScreen.
            farmerId: 0,
            displayLabel: AppStrings.plantationTitle(id),
            requestBody: body,
            userLocation: userLoc,
          );
      _lastSaveQueued = true;
      saveWarning = _queuedNotice;
      return true;
    } catch (e) {
      debugPrint('[edit] enqueue failed: $e');
      errorMessage = AppStrings.networkError;
      return false;
    }
  }

  /// Сохранение joyida-экрана: валидация, PATCH с GPS-проверкой, затем
  /// удаление помеченных фото, PDF и комментарий.
  Future<bool> saveAllChanges(WidgetRef ref, int id) =>
      _save(ref, id, checkLocation: true);

  /// Сохранение remote-экрана — только административные поля, без GPS.
  Future<bool> editPlantationRemote(WidgetRef ref, int id) =>
      _save(ref, id, checkLocation: false);

  Future<bool> _save(WidgetRef ref, int id,
      {required bool checkLocation}) async {
    if (isBusy) return false;
    final requiredError =
        checkLocation ? validateFields(ref) : validateRemoteFields(ref);
    if (requiredError != null) {
      errorMessage = requiredError;
      return false;
    }

    _finishing = true;
    try {
      if (!await _patchPlantation(ref, id, checkLocation: checkLocation)) {
        return false;
      }
      await _finishSave(ref, id);
      // Пока экран закрывается, сворачивание не должно вернуть черновик.
      _loadedState = null;
      await DraftStore.instance.clearEditDraft(id);
      return true;
    } finally {
      _finishing = false;
      notifyListeners();
    }
  }

  /// Шаги после PATCH. Ни один не отменяет уже сохранённую правку: что не
  /// ушло — перечисляем в [saveWarning].
  Future<void> _finishSave(WidgetRef ref, int id) async {
    final queue = ref.read(uploadQueueServiceProvider);
    final rawComment = commentsController.text.trim();
    // Санитизация комментария для защиты от XSS
    final comment =
        rawComment.isEmpty ? '' : SanitizationUtils.sanitizeComment(rawComment);
    final warnings = <String>[if (saveWarning != null) saveWarning!];

    if (_lastSaveQueued) {
      // Офлайн-очередь везёт JSON-правку и новые фото, остальное — нет.
      final replaced = _newPhotos.any((p) => p.replaces != null);
      final notQueued = await _enqueueNewPhotos(queue, id);
      if (notQueued > 0) {
        warnings.add("$notQueued ta rasm navbatga qöyilmadi.");
      }
      if (_imagesToDelete.isNotEmpty ||
          replaced ||
          dealFilePath != null ||
          resolutionFilePath != null ||
          comment.isNotEmpty) {
        warnings.add("Rasm öçiriş, PDF fayl va izoh yuborilmadi — internet "
            "tiklangaç qayta kiriting.");
      }
    } else {
      final photos = await syncPhotos(
        deletes: List.of(_imagesToDelete),
        uploads: [for (final p in _newPhotos) (p.file.path, p.replaces)],
        upload: (path) async {
          final resp = await _appRepositoryImpl.postPlantationImage(
              id: id, filePath: path);
          final ok = resp.statusCode == 200 || resp.statusCode == 201;
          if (!ok) debugPrint('[edit] photo upload failed: ${resp.data}');
          return ok;
        },
        delete: (imageId) async {
          final result = await _appRepositoryImpl.deletePlantationImage(
              plantationId: id, imageId: imageId);
          // 404 «Изображение не найдено»: фото к этому моменту уже удалено
          // на бэке — не пугаем «rasm öçirilmadi».
          return result == "success" || result == "not_found";
        },
        onUploading: (k) {
          _uploadingIndex = images.length + k;
          notifyListeners();
        },
      );
      _uploadingIndex = null;
      _imagesToDelete.clear();
      _newPhotos.clear();
      if (photos.failedUploads > 0) {
        warnings.add("${photos.failedUploads} ta rasm yuklanmadi.");
      }
      if (photos.lost > 0) {
        warnings.add("${photos.lost} ta rasm yuklanmadi, eskisi öçirildi.");
      }
      if (photos.failedDeletes > 0) {
        warnings.add("${photos.failedDeletes} ta rasm öçirilmadi.");
      }
      if (!await _uploadDocFile(id, isDeal: true)) {
        warnings.add("Şartnoma fayli yuklanmadi.");
      }
      if (!await _uploadDocFile(id, isDeal: false)) {
        warnings.add("Qaror fayli yuklanmadi.");
      }
      if (comment.isNotEmpty && !await _addComment(id, comment)) {
        warnings.add("Izoh yuborilmadi.");
      }
    }
    saveWarning = warnings.isEmpty ? null : warnings.join(' ');
  }

  Future<bool> _addComment(int id, String text) async {
    try {
      final response = await _appRepositoryImpl.addPlantationComment(
        plantationId: id,
        body: text,
        isModeration: false,
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint("EditVM: comment failed: $e");
      return false;
    }
  }

  /// Дубликат номера договора отсекает проверка шторки.
  void addSubsidiyaList(WidgetRef ref) {
    // Убираем пробелы-разделители тысяч из суммы перед парсингом
    final rawAmount = subsidiyaAmount.text.replaceAll(RegExp(r'[^0-9]'), '');
    selectedEditSubsidy.add(Subsidy(
      year: int.tryParse(subsidiyaYear.text.trim()) ?? 0,
      contractNumber: subsidiyaContract.text.trim(),
      amount: double.tryParse(rawAmount) ?? 0.0,
      direction: _selectedEnergy,
      efficiency: ref.read(switchEfficiency),
    ));
    _clearErroredField();
    resetSubsudy(ref);
  }

  void removeSubsidy(int index) {
    selectedEditSubsidy.removeAt(index);
    if (erroredField == 'subsidies') _clearErroredField();
    notifyListeners();
  }

  /// Загрузить информацию о пользователе (isSpecialUser) из storage
  Future<void> loadUserInfo() async {
    _isSpecialUser =
        await AppStorage.$readBool(key: StorageKey.isSpecialUser) ?? false;
  }

  /// Выбор фото для слота. [replaceIndex] — «Boşqa rasmga almaştiriş»:
  /// прежнее фото помечается на удаление. До «Saqlaş» фото только на
  /// телефоне: выход без сохранения ничего на сервере не меняет.
  Future<void> showImagePicker(BuildContext context, int cardId,
      {int? replaceIndex}) async {
    await loadUserInfo();
    if (!context.mounted) return;

    // Галерея — только для специальных пользователей; остальным сразу камера.
    final ImageSource? source = !_isSpecialUser
        ? ImageSource.camera
        : await showModalBottomSheet<ImageSource>(
            context: context,
            showDragHandle: true,
            builder: (context) {
              return SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.camera_alt_outlined),
                      title: const Text('Kamera'),
                      onTap: () => Navigator.pop(context, ImageSource.camera),
                    ),
                    ListTile(
                      leading: const Icon(Icons.photo_library_outlined),
                      title: const Text('Galereya'),
                      onTap: () => Navigator.pop(context, ImageSource.gallery),
                    ),
                  ],
                ),
              );
            },
          );
    if (source == null || !context.mounted) return;

    final result = await _pickPhoto(source, replaceIndex);
    if (result != null && context.mounted) {
      AppSnackBar.show(context, message: result.$1, type: result.$2);
    }
  }

  /// Текст и тип тоста; null — пользователь ничего не выбрал.
  Future<(String, AppBannerType)?> _pickPhoto(
      ImageSource source, int? replaceIndex) async {
    if (_isPickerActive) return null;
    _isPickerActive = true;
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (picked == null) return null;
      if (!Utils.isValidImageFormat(picked.path)) {
        return (
          "Faqat JPEG yoki JPG formatidagi rasmlar qabul qilinadi",
          AppBannerType.error
        );
      }
      addLocalPhoto(File(picked.path), replaceIndex: replaceIndex);
      return (
        replaceIndex == null
            ? "Rasm saqlaş tugmasi bosilganda yuboriladi"
            : "Rasm almaştirildi. Saqlaş tugmasi bosilganda yuboriladi",
        AppBannerType.success
      );
    } catch (e) {
      debugPrint('[edit] pickImage failed: $e');
      return ("Rasmni olib bölmadi", AppBannerType.error);
    } finally {
      _isPickerActive = false;
    }
  }

  /// Новое фото в слот после серверных; [replaceIndex] — какое заменяет.
  /// Заменяемое серверное фото скрывается, но удалится только после
  /// загрузки замены.
  @visibleForTesting
  void addLocalPhoto(File file, {int? replaceIndex}) {
    int? replaces;
    if (replaceIndex != null && replaceIndex < images.length) {
      if (replaceIndex < imageIds.length) {
        replaces = imageIds.removeAt(replaceIndex);
        images.removeAt(replaceIndex);
      }
    } else if (replaceIndex != null) {
      final k = replaceIndex - images.length;
      // Замена замены — наследует, какое серверное фото заменяет.
      if (k < _newPhotos.length) replaces = _newPhotos.removeAt(k).replaces;
    }
    _newPhotos.add((file: file, replaces: replaces));
    if (erroredField == 'images') _clearErroredField();
    notifyListeners();
  }

  /// Порядок отправки фото по «Saqlaş». Бэк не делает это одной операцией
  /// и проверяет лимит фото на загрузке (docs/backend-requests/
  /// 2026-12-17-atomic-mobile-update.md), поэтому: простые удаления — первыми,
  /// освобождают места; замена удаляет старое только после загрузки нового;
  /// не загрузилось — удаляем старое (вдруг лимит) и пробуем ещё раз.
  /// ponytail: уйдёт, когда бэк примет фото в mobile-update одной транзакцией.
  @visibleForTesting
  static Future<PhotoSyncResult> syncPhotos({
    required List<int> deletes,
    required List<(String, int?)> uploads,
    required Future<bool> Function(String path) upload,
    required Future<bool> Function(int imageId) delete,
    void Function(int index)? onUploading,
  }) async {
    var failedUploads = 0, lost = 0, failedDeletes = 0;
    for (final imageId in deletes) {
      if (!await delete(imageId)) failedDeletes++;
    }
    for (var k = 0; k < uploads.length; k++) {
      final (path, replaces) = uploads[k];
      onUploading?.call(k);
      if (await upload(path)) {
        if (replaces != null && !await delete(replaces)) failedDeletes++;
        continue;
      }
      if (replaces == null) {
        failedUploads++;
        continue;
      }
      // Старое не удалилось — оно остаётся, новое не загружено.
      if (!await delete(replaces)) {
        failedUploads++;
        continue;
      }
      if (!await upload(path)) lost++;
    }
    return (
      failedUploads: failedUploads,
      lost: lost,
      failedDeletes: failedDeletes,
    );
  }

  /// Сохранение ушло в офлайн-очередь — новые фото туда же, своими
  /// записями. Возвращает число неудач.
  Future<int> _enqueueNewPhotos(UploadQueueService queue, int id) async {
    var failed = 0;
    for (final photo in _newPhotos) {
      try {
        await queue.enqueuePhotoOnly(
          plantationId: id,
          farmerId: 0,
          displayLabel: AppStrings.plantationTitle(id),
          imagePath: photo.file.path,
        );
      } catch (e) {
        debugPrint('[edit] offline photo enqueue failed: $e');
        failed++;
      }
    }
    _newPhotos.clear();
    return failed;
  }

  // ===== deal_file / resolution_file (PDF) =====
  //
  // mobile-update (PATCH формы) — JSON-only, поэтому PDF уходит отдельным
  // multipart-запросом на /api/plantations/{id}/. При выборе файл только
  // запоминается, а отправляется после успешного сохранения — как и
  // остальные правки, не в обход кнопки «Saqlash».
  String? dealFilePath;
  String? resolutionFilePath;
  bool isUploadingDealFile = false;
  bool isUploadingResolutionFile = false;

  /// Возвращает текст ошибки или null.
  Future<String?> pickDocFile({required bool isDeal}) async {
    PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(
          type: FileType.custom, allowedExtensions: ['pdf']);
    } catch (e) {
      debugPrint('[edit] pickDocFile failed: $e');
      return "Faylni tanlab bölmadi";
    }
    final path = picked?.path;
    if (path == null) return null;
    final problem = await checkDocFile(path);
    if (problem != null) return problem;
    if (isDeal) {
      dealFilePath = path;
    } else {
      resolutionFilePath = path;
    }
    _clearErroredField();
    notifyListeners();
    return null;
  }

  /// Отменяет выбранный, но ещё не отправленный PDF.
  void clearDocFile({required bool isDeal}) {
    if (isDeal) {
      dealFilePath = null;
    } else {
      resolutionFilePath = null;
    }
    _clearErroredField();
    notifyListeners();
  }

  /// true — файла не было или он загружен.
  Future<bool> _uploadDocFile(int id, {required bool isDeal}) async {
    final path = isDeal ? dealFilePath : resolutionFilePath;
    if (path == null) return true;
    if (isDeal) {
      isUploadingDealFile = true;
    } else {
      isUploadingResolutionFile = true;
    }
    notifyListeners();
    try {
      final resp = await _appRepositoryImpl.uploadPlantationDocFile(
        id: id,
        fieldName: isDeal ? 'deal_file' : 'resolution_file',
        filePath: path,
      );
      if (resp.statusCode != 200 && resp.statusCode != 201) {
        debugPrint('[edit] doc upload failed: ${resp.data}');
        return false;
      }
      final data = resp.data;
      if (isDeal) {
        if (data is Map) {
          plantationModel.dealFile = data['deal_file']?.toString();
        }
        dealFilePath = null;
      } else {
        if (data is Map) {
          plantationModel.resolutionFile = data['resolution_file']?.toString();
        }
        resolutionFilePath = null;
      }
      return true;
    } catch (e) {
      debugPrint('[edit] doc upload failed: $e');
      return false;
    } finally {
      if (isDeal) {
        isUploadingDealFile = false;
      } else {
        isUploadingResolutionFile = false;
      }
      notifyListeners();
    }
  }

  static const _noReference =
      "Röyxat yuklanmadi. Internetni tekşirib, qayta urinib köring";

  Future<void> getFruit() async {
    isLoading2 = true;
    fruitLoadError = null;
    notifyListeners();
    try {
      final data = await _appRepositoryImpl.getFruits();
      if (data != null) fruitList = fruitModelFromJson(data);
    } catch (e) {
      debugPrint('[edit] getFruit failed: $e');
    } finally {
      if (fruitList.isEmpty) fruitLoadError = _noReference;
      isLoading2 = false;
      notifyListeners();
    }
  }

  /// Навы и пайвандтаги выбранной мевы. Ответ для мевы, которую уже
  /// сменили, отбрасывается — иначе списки A перезаписали бы списки B.
  Future<void> loadFruitDetails(FruitModel fruit) async {
    fruitVerityList = [];
    fruitRootList = [];
    isLoadingFruitDetails = true;
    varietyLoadError = null;
    notifyListeners();
    List<FruitVarietyModel>? varieties;
    List<FruitRootstocksModel> roots = [];
    try {
      final results = await Future.wait([
        _appRepositoryImpl.getFruitsVerity(verity: fruit.id.toString()),
        _appRepositoryImpl.getFruitsRootstocks(rootstocks: fruit.name),
      ]);
      if (results[0] != null) {
        varieties = fruitVarietyModelFromJson(results[0]!);
      }
      if (results[1] != null) {
        roots = fruitRootstocksModelFromJson(results[1]!);
      }
    } catch (e) {
      debugPrint('[edit] loadFruitDetails failed: $e');
    }
    if (selectedFruit != fruit) {
      // Меву сбросили — спиннер снимаем здесь; сменили — снимет её загрузка.
      if (selectedFruit == null) {
        isLoadingFruitDetails = false;
        notifyListeners();
      }
      return;
    }
    fruitVerityList = varieties ?? [];
    fruitRootList = roots;
    if (varieties == null) {
      varietyLoadError = _noReference;
    } else if (varieties.isEmpty) {
      varietyLoadError = "Bu meva uçun navlar topilmadi";
    }
    isLoadingFruitDetails = false;
    notifyListeners();
  }

  /// Резолвит fruit/variety/rootstock id для fruit_areas, полученных из
  /// GET с fruit/variety/rootstock как имя-строка (fruit==null после
  /// FruitArea.fromJson). Ищет id по имени через справочники — без этого
  /// такие записи отфильтровываются в _currentFruitAreas() и теряются
  /// при следующем PATCH.
  Future<void> _resolveUnresolvedFruitAreas() async {
    final unresolved =
        selectedDetails.where((d) => d.fruit == null && d.fruitName != null);
    if (unresolved.isEmpty) return;

    if (fruitList.isEmpty) {
      final data = await _appRepositoryImpl.getFruits();
      if (data == null) return;
      try {
        fruitList = fruitModelFromJson(data);
      } catch (_) {
        return;
      }
    }

    for (final detail in unresolved) {
      final fruit = fruitList
          .where((f) => _sameName(f.name, detail.fruitName))
          .cast<FruitModel?>()
          .firstOrNull;
      if (fruit == null) continue;
      detail.fruit = fruit.id;

      if (detail.variety == null && detail.varietyName != null) {
        final varietyData = await _appRepositoryImpl.getFruitsVerity(
            verity: fruit.id.toString());
        if (varietyData != null) {
          try {
            final varieties = fruitVarietyModelFromJson(varietyData);
            final variety = varieties
                .where((v) => _sameName(v.name, detail.varietyName))
                .cast<FruitVarietyModel?>()
                .firstOrNull;
            if (variety != null) detail.variety = variety.id;
          } catch (_) {}
        }
      }

      if (detail.rootstock == null && detail.rootstockName != null) {
        final rootstockData = await _appRepositoryImpl.getFruitsRootstocks(
            rootstocks: fruit.name);
        if (rootstockData != null) {
          try {
            final rootstocks = fruitRootstocksModelFromJson(rootstockData);
            final rootstock = rootstocks
                .where((r) => _sameName(r.name, detail.rootstockName))
                .cast<FruitRootstocksModel?>()
                .firstOrNull;
            if (rootstock != null) detail.rootstock = rootstock.id;
          } catch (_) {}
        }
      }
    }
    notifyListeners();
  }

  /// Чистая форма субсидии: при открытии и после закрытия шторки (в том
  /// числе смахиванием).
  void resetSubsudy(WidgetRef ref) {
    subsidiyaYear.clear();
    subsidiyaContract.clear();
    subsidiyaAmount.clear();
    _selectedEnergy = null;
    ref.read(switchEfficiency.notifier).state = false;
    notifyListeners();
  }

  // ===== Контур плантации (перерисовка необязательна) =====

  /// Контур перерисован и отличается от сохранённого.
  bool get contourChanged =>
      jsonEncode(plantationModel.coordinates) !=
      jsonEncode(originalPlantationModel.coordinates);

  /// Новый контур с экрана рисования: уходит в PATCH, и по нему же
  /// проверяются участки (внутри, сумма площадей).
  void applyContour(List<LatLng> points) {
    plantationModel.coordinates = [
      for (final p in points)
        Coordinate(latitude: p.latitude, longitude: p.longitude),
    ];
    plantationModel.chegaraArea = polygonAreaHa(points);
    notifyListeners();
  }

  void resetContour() {
    plantationModel.coordinates = originalPlantationModel.coordinates;
    plantationModel.chegaraArea = originalPlantationModel.chegaraArea;
    notifyListeners();
  }

  // ===== Участки (GA-32) =====

  @override
  List<Coordinate> get subAreaContour => plantationModel.coordinates ?? [];

  @override
  double? get subAreaContourHa => plantationModel.chegaraArea;

  @override
  TextEditingController subAreaController(SubAreaKind kind) => switch (kind) {
        SubAreaKind.fruit => cultivatedArea,
        SubAreaKind.empty => emptyArea,
        SubAreaKind.notUsable => notUsableArea,
      };

  @override
  String subAreaField(SubAreaKind kind) => switch (kind) {
        SubAreaKind.fruit => 'sheet_area',
        SubAreaKind.empty => 'empty_area',
        SubAreaKind.notUsable => 'not_usable_area',
      };

  @override
  List<(double, List<Coordinate>?)> get subAreaZones => [
        for (final d in selectedDetails)
          (
            d.iqtisodiysamarasiz == true
                ? d.economicInefficientArea ?? 0
                : d.area ?? 0,
            d.coordinates,
          ),
      ];

  @override
  int? get subAreaEditingIndex => editingDetailIndex;

  @override
  String get subAreaZonesField => 'fruit_areas';

  @override
  List<List<Coordinate>> subAreaExtra(SubAreaKind kind) => switch (kind) {
        SubAreaKind.fruit => const [],
        SubAreaKind.empty =>
          originalPlantationModel.emptyAreaPolygons.skip(1).toList(),
        SubAreaKind.notUsable =>
          originalPlantationModel.notUsableAreaPolygons.skip(1).toList(),
      };

  @override
  String subAreaFail(String field, String message) =>
      _report((field, message)) ?? message;

  @override
  void subAreaClearError(String field) {
    if (erroredField == field) _clearErroredField();
  }

  void _loadSubAreas() {
    emptyAreaPolygon = plantationModel.emptyAreaPolygons.firstOrNull;
    notUsableAreaPolygon = plantationModel.notUsableAreaPolygons.firstOrNull;
  }

  @visibleForTesting
  void loadSubAreasForTest() => _loadSubAreas();

  /// Индекс фрукта, который сейчас правится в EditFruitBottomShit, или
  /// null, если форма открыта для добавления нового.
  int? editingDetailIndex;

  bool get isEditingDetail => editingDetailIndex != null;

  /// Открывает форму фрукта, заполненную значениями [index]. Фрукт остаётся
  /// в списке, пока не нажато «Saqlash»: закрытие формы ничего не меняет.
  /// Индекс фрукта, для которого грузятся справочники перед открытием
  /// формы; повторные нажатия в это время игнорируются.
  int? openingDetailIndex;

  /// Справочники грузятся для нового фрукта (кнопка «Meva maydonini qöşiş»).
  bool openingNewDetail = false;

  /// Форма фрукта открывается — вторую (добавление или правку) не открываем:
  /// обе работают с одними контроллерами.
  bool get isOpeningDetail => openingDetailIndex != null || openingNewDetail;

  Future<void> addDetail(WidgetRef ref, BuildContext context) async {
    if (isOpeningDetail) return;
    // Чистая форма до открытия (resetFields сбрасывает и свитчи).
    resetFields(ref);
    openingNewDetail = true;
    notifyListeners();
    try {
      await getFruit();
    } finally {
      openingNewDetail = false;
      notifyListeners();
    }
    if (!context.mounted) return;

    await showFormSheet(context, (_) => EditFruitBottomShit(viewModelm: this));

    // Шторку закрыли любым способом — сбрасываем форму.
    resetFields(ref);
  }

  Future<void> editDetailAt(
      int index, WidgetRef ref, BuildContext context) async {
    if (index < 0 || index >= selectedDetails.length) return;
    if (isOpeningDetail) return;
    openingDetailIndex = index;
    notifyListeners();
    try {
      await _prefillDetail(index, ref);
    } finally {
      openingDetailIndex = null;
      notifyListeners();
    }
    if (!context.mounted) return;

    await showFormSheet(context, (_) => EditFruitBottomShit(viewModelm: this));

    // Форма закрыта (сохранено, отменено или смахнута) — сбрасываем.
    resetFields(ref);
  }

  Future<void> _prefillDetail(int index, WidgetRef ref) async {
    final fa = selectedDetails[index];
    _resetFieldsInternal();
    editingDetailIndex = index;
    resetSheetSubArea(fa.coordinates);

    await getFruit();
    selectedFruit = fruitList
            .where((f) => f.id == fa.fruit)
            .cast<FruitModel?>()
            .firstOrNull ??
        fruitList
            .where((f) => _sameName(f.name, fa.fruitName))
            .cast<FruitModel?>()
            .firstOrNull;

    final fruit = selectedFruit;
    if (fruit != null) {
      await loadFruitDetails(fruit);
      selectedFruitVariety = fruitVerityList
              .where((v) => v.id == fa.variety)
              .cast<FruitVarietyModel?>()
              .firstOrNull ??
          fruitVerityList
              .where((v) => _sameName(v.name, fa.varietyName))
              .cast<FruitVarietyModel?>()
              .firstOrNull;
      selectedFruitRoot = fruitRootList
              .where((r) => r.id == fa.rootstock)
              .cast<FruitRootstocksModel?>()
              .firstOrNull ??
          fruitRootList
              .where((r) => _sameName(r.name, fa.rootstockName))
              .cast<FruitRootstocksModel?>()
              .firstOrNull;
    }

    // Пока грузились справочники, строку могли размонтировать.
    if (!ref.context.mounted) return;
    final isIqtisodiy = fa.iqtisodiysamarasiz == true;
    ref.read(switchIqtisodiy.notifier).state = isIqtisodiy;
    if (isIqtisodiy) {
      economicInefficientAreaController.text =
          _displayNumber(fa.economicInefficientArea);
      ref.read(switchFenced.notifier).state = false;
    } else {
      _selectedDate2 = plantedDateFromApi(fa.plantedDate, fa.plantedYear);
      cultivatedArea.text = _displayNumber(fa.area);
      tonnaController.text = _displayNumber(fa.weight);
      // Схема приходит как "4X2", "4x2" или "4×2".
      final parts = (fa.schema ?? '').split(RegExp(r'[xX×*]'));
      if (parts.length == 2) {
        sxema1.text = parts[0].trim().replaceAll('.', ',');
        sxema2.text = parts[1].trim().replaceAll('.', ',');
      }
      ref.read(switchFenced.notifier).state = fa.fenced ?? false;
    }
    notifyListeners();
  }

  /// 3.0 → "3", 2.5 → "2.5", null → "".
  static String _plainNumber(num? v) {
    if (v == null) return '';
    return v == v.truncateToDouble() ? v.toInt().toString() : v.toString();
  }

  /// Для поля ввода: десятичная запятая, как в formatHectares.
  static String _displayNumber(num? v) => _plainNumber(v).replaceAll('.', ',');

  static String _positiveOrEmpty(num? v) =>
      v != null && v > 0 ? _displayNumber(v) : '';

  /// Новый фрукт — в конец; правка — на то же место.
  void _putDetail(FruitArea fa) {
    // Полигон зоны — то, что сейчас в шторке: prefill кладёт туда прежний,
    // «Öçiriş» его снимает. Экономически неэффективную зону не рисуют.
    fa.coordinates = fa.iqtisodiysamarasiz == true ? null : sheetPolygon;
    final i = editingDetailIndex;
    if (i != null && i < selectedDetails.length) {
      selectedDetails[i] = fa;
    } else {
      selectedDetails.add(fa);
    }
    editingDetailIndex = null;
  }

  void removeDetailAt(int index) {
    if (index < selectedDetails.length) {
      selectedDetails.removeAt(index);
    }
    if (erroredField == 'fruit_areas') _clearErroredField();
    notifyListeners();
  }

  void addSelectedDetail(WidgetRef ref) {
    final isIqtisodiy = ref.read(switchIqtisodiy);

    if (selectedFruit == null || selectedFruitVariety == null) {
      return;
    }

    // Экономически неэффективная площадь
    if (isIqtisodiy) {
      final econ = _num(economicInefficientAreaController) ?? 0.0;

      final fa = FruitArea(
        fruit: selectedFruit?.id,
        variety: selectedFruitVariety?.id,
        rootstock: null, // Всегда null для iqtisodiy=true (поле скрыто в UI)
        fruitName: selectedFruit?.name,
        varietyName: selectedFruitVariety?.name,
        rootstockName: null,
        plantedYear: null,
        area: 0.0,
        schema: null,
        weight: null,
        fenced: null,
        hundredweight: null,
        kochatSoni: null,
        iqtisodiysamarasiz: true,
        economicInefficientArea: econ,
      );
      _putDetail(fa);
      _clearErroredField();
      _resetFieldsInternal();
      notifyListeners();
      return;
    }

    // Обычная посадка
    if (selectedDate2 != null &&
        cultivatedArea.text.isNotEmpty &&
        sxema1.text.isNotEmpty &&
        sxema2.text.isNotEmpty) {
      final year = selectedDate2!.year.toString();
      final areaVal = _num(cultivatedArea) ?? 0.0;

      final fa = FruitArea(
        fruit: selectedFruit?.id,
        variety: selectedFruitVariety?.id,
        rootstock: selectedFruitRoot?.id,
        fruitName: selectedFruit?.name,
        varietyName: selectedFruitVariety?.name,
        rootstockName: selectedFruitRoot?.name,
        plantedYear: int.tryParse(year) ?? 0,
        plantedDate: plantedDateForApi(selectedDate2!),
        area: areaVal,
        schema: "${_norm(sxema1.text)}X${_norm(sxema2.text)}",
        // Неверное значение отсекает проверка шторки.
        weight: _num(tonnaController),
        fenced: ref.read(switchFenced),
        hundredweight: null,
        kochatSoni: null,
        iqtisodiysamarasiz: false,
      );

      _putDetail(fa);
      _clearErroredField();
      _resetFieldsInternal();
      notifyListeners();
    }
  }

  void _resetFieldsInternal() {
    resetSheetSubArea(null);
    // Ошибка рисования из шторки не переезжает в шторку другой зоны.
    if (erroredField == 'sheet_area') _clearErroredField();
    selectedFruit = null;
    selectedFruitVariety = null;
    selectedFruitRoot = null;
    _selectedDate2 = null;
    cultivatedArea.clear();
    sxema1.clear();
    sxema2.clear();
    tonnaController.clear();
    economicInefficientAreaController.clear();
    notifyListeners();
  }

  void resetFields(WidgetRef ref) {
    editingDetailIndex = null;
    _resetFieldsInternal();
    // Кнопку/строку могли размонтировать, пока была открыта шторка.
    if (!ref.context.mounted) return;
    ref.read(switchIqtisodiy.notifier).state = false;
    ref.read(switchFenced.notifier).state = false;
  }

  int? _selectedPlantationType;
  int? get selectedPlantationType => _selectedPlantationType;
  void setPlantationType(int? value) {
    _selectedPlantationType = value;
    _clearErroredField();
    // Type-specific dropdowns (bog/uzum/issiqxona type + bog subtype) are
    // each shown only for their matching plantationType — switching away
    // must clear all of them, otherwise a stale selection from a
    // previous type stays in the payload invisibly and the backend
    // rejects it ("Для данного типа нет подтипов").
    if (value != 1) {
      _selectedBogType = null;
      _selectedBogSubtype = null;
    }
    if (value != 2) {
      _selectedUzumType = null;
    }
    if (value != 3) {
      _selectedIssiqxonaType = null;
    }
    notifyListeners();
  }

  int? _selectedBogType;
  int? get selectedBogType => _selectedBogType;
  void setBogType(int? value) {
    _selectedBogType = value;
    _clearErroredField();
    // Subtype-дропдаун виден только при bogType == 1 (intensiv).
    if (value != 1) {
      _selectedBogSubtype = null;
    }
    notifyListeners();
  }

  int? _selectedBogSubtype;
  int? get selectedBogSubtype => _selectedBogSubtype;
  void setBogSubtype(int? value) {
    _selectedBogSubtype = value;
    _clearErroredField();
    notifyListeners();
  }

  int? _selectedUzumType;
  int? get selectedUzumType => _selectedUzumType;
  void setUzumType(int? value) {
    _selectedUzumType = value;
    _clearErroredField();
    notifyListeners();
  }

  int? _selectedIssiqxonaType;
  int? get selectedIssiqxonaType => _selectedIssiqxonaType;
  void setIssiqxonaType(int? value) {
    _selectedIssiqxonaType = value;
    _clearErroredField();
    notifyListeners();
  }

  // Kontur operations
  /// Возвращает текст ошибки или null.
  String? addKonturNumber() {
    final value = normalizeKontur(konturInputController.text);
    if (value.isEmpty) return null;
    if (konturNumbers.any((k) => normalizeKontur(k) == value)) {
      return "Bu kontur raqami allaqaçon qöşilgan";
    }
    konturNumbers.add(value);
    konturInputController.clear();
    _clearErroredField();
    notifyListeners();
    return null;
  }

  void removeKonturAt(int index) {
    if (index < 0 || index >= konturNumbers.length) return;
    konturNumbers.removeAt(index);
    notifyListeners();
  }

  // ======== Setters used by UI ========
  void setSelectedDate(DateTime date) {
    _selectedDate = date;
    _clearErroredField();
    plantationModel.gardenEstablishedYear = date.year;
    notifyListeners();
  }

  void setSelectedDate2(DateTime date) {
    _selectedDate2 = date;
    notifyListeners();
  }

  void clearSelectedDate2() {
    _selectedDate2 = null;
    notifyListeners();
  }

  void setYerTuri(int? yerTuri) {
    _selectedYerTuriMap = yerTuri;
    _clearErroredField();
    notifyListeners();
  }

  void setEnergy(int? energy) {
    _selectedEnergy = energy;
    notifyListeners();
  }

  void setUnumdorlikValue(double value) {
    unumdorlikValue = value.roundToDouble().clamp(1, 100);
    notifyListeners();
  }

  /// empty + not_usable + все фрукты (обычная или iqtisodiy-площадь) +
  /// фрукт, заполняемый в шторке. Правимый фрукт берётся из полей формы,
  /// его старая запись в списке пропускается — иначе посчитан дважды.
  double getTotalArea(WidgetRef ref) {
    var total = (_num(emptyArea) ?? 0.0) + (_num(notUsableArea) ?? 0.0);
    for (var i = 0; i < selectedDetails.length; i++) {
      if (i == editingDetailIndex) continue;
      final fa = selectedDetails[i];
      total += fruitAreaOf(
          iqtisodiysamarasiz: fa.iqtisodiysamarasiz,
          area: fa.area,
          economicInefficientArea: fa.economicInefficientArea);
    }
    total += _num(ref.read(switchIqtisodiy)
            ? economicInefficientAreaController
            : cultivatedArea) ??
        0.0;
    return total;
  }

  void setSubsidiya(String value) {
    subsidiyaYear.text = value;
    notifyListeners();
  }

  void setFruit(FruitModel? fruit) {
    selectedFruit = fruit;
    notifyListeners();
  }

  void setFruitVariety(FruitVarietyModel? fruitVariety) {
    selectedFruitVariety = fruitVariety;
    notifyListeners();
  }

  void setFruitRoot(FruitRootstocksModel? fruitRoot) {
    selectedFruitRoot = fruitRoot;
    notifyListeners();
  }

  // ======== Image helpers used by UI ========
  List<String> get existingImages => images;

  @visibleForTesting
  void applyImages(EditPlantationModel model, Object? decoded) {
    images = model.images ?? images;
    final imgs = decoded is Map<String, dynamic> ? decoded['images'] : null;
    if (imgs is List) {
      imageIds = [
        for (final e in imgs)
          if (e is Map<String, dynamic> && e['id'] is int) e['id'] as int
      ];
    }
  }

  /// Помечает фото на удаление; на сервере оно удалится при сохранении.
  /// false — id фото неизвестен, удалить нельзя.
  bool removeExistingImage(int index) {
    // Ещё не отправленное фото — просто убираем с телефона.
    if (index >= images.length) {
      final k = index - images.length;
      if (k >= _newPhotos.length) return false;
      // Убрали замену — заменяемое серверное фото пользователь уже не хотел.
      if (_newPhotos.removeAt(k).replaces case final replaced?) {
        _imagesToDelete.add(replaced);
      }
      notifyListeners();
      return true;
    }
    if (index >= imageIds.length) return false;
    _markImageForDeletion(imageIds[index]);
    return true;
  }

  void _markImageForDeletion(int imageId) {
    final index = imageIds.indexOf(imageId);
    if (index == -1) return;
    _imagesToDelete.add(imageId);
    imageIds.removeAt(index);
    if (index < images.length) images.removeAt(index);
    notifyListeners();
  }

  @override
  void dispose() {
    notUsableArea.dispose();
    emptyArea.dispose();
    dealNumberController.dispose();
    resolutionNumberController.dispose();
    investmentXorijiyAmount.dispose();
    investmentMahhalliyAmount.dispose();
    irrigationAreaController.dispose();
    irrigationSystemsCount.dispose();
    subsidiyaYear.dispose();
    subsidiyaContract.dispose();
    subsidiyaAmount.dispose();
    trellisTemirInstalledArea.dispose();
    trellisTemirCount.dispose();
    trellisBetonInstalledArea.dispose();
    trellisBetonCount.dispose();
    cultivatedArea.dispose();
    sxema1.dispose();
    sxema2.dispose();
    konturInputController.dispose();
    commentsController.dispose();
    tonnaController.dispose();
    economicInefficientAreaController.dispose();
    // Dispose динамических контроллеров резервуаров
    // (основные reservoirsBetonliVolume/reservoirsQoplamaliVolume уже в списках)
    for (final c in reservoirsBetonliVolumes) {
      c.dispose();
    }
    for (final c in reservoirsQoplamaliVolumes) {
      c.dispose();
    }
    super.dispose();
  }
}
