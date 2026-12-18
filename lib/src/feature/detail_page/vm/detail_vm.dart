import 'dart:async';
import 'dart:convert';
import 'dart:developer' as p;
import 'dart:io';

import 'package:agro_employee_public/src/core/setting/setup.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_rootstocks_model.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_verity_modell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:l/l.dart';
import 'package:uuid/uuid.dart';

import '../../../data/model/plantation/new_plantation_model.dart';
import '../../../data/repository/app_repository_impl.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/draft_store.dart';
import '../../../core/storage/upload_queue_store.dart';
import '../../../core/queue/upload_queue_provider.dart';
import '../../../core/utils/date_utils.dart'
    show plantedDateForApi, plantedDateFromApi;
import '../../../core/utils/api_error_parser.dart';
import '../../../core/utils/area_format.dart';
import '../../../core/queue/upload_queue_service.dart';
import '../../../core/utils/network_utils.dart';
import '../../../core/utils/sanitization_utils.dart';
import '../../../core/utils/utils.dart';
import '../../../../design_system/components/banners.dart';
import '../../google_map/sub_area_request.dart';
import 'sub_area_form.dart';

final detailVM = ChangeNotifierProvider.autoDispose<DetailVM>((ref) {
  return DetailVM();
});

class DetailVM extends ChangeNotifier with SubAreaForm {
  bool postLoading = false;
  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  // Справочники, пикер и отправка завершаются после ухода с формы —
  // уведомление уже уничтоженного notifier'а в debug падает.
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // Set: основные контроллеры резервуаров лежат и в списках.
    for (final c in {
      notUsableArea,
      emptyArea,
      dealNumberController,
      resolutionNumberController,
      konturInputController,
      tomchiSystemsArea,
      tomchiSystemsCount,
      investmentMahhalliyAmount,
      investmentXorijiyAmount,
      subsidiyaContract,
      subsidiyaAmount,
      trellisTemirInstalledArea,
      trellisTemirCount,
      trellisBetonInstalledArea,
      trellisBetonCount,
      reservoirsQoplamaliVolume,
      reservoirsBetonliVolume,
      ...reservoirsBetonliVolumes,
      ...reservoirsQoplamaliVolumes,
      cultivatedArea,
      sxema1,
      sxema2,
      economicInefficientAreaController,
      tonnaController,
      commentsController,
    }) {
      c.dispose();
    }
    super.dispose();
  }

  // Вспомогательная функция для форматирования чисел без .0
  String formatNumber(dynamic value) {
    if (value == null) return "0";
    if (value is double) {
      return value == value.toInt().toDouble()
          ? value.toInt().toString()
          : value.toString();
    }
    if (value is int) {
      return value.toString();
    }
    return value.toString();
  }

  String _norm(String v) => v.replaceAll(',', '.');

  /// Число обратно в поле — с запятой, как его показывает decimalFormatter.
  String _fieldNum(num? v) => formatNumber(v).replaceAll('.', ',');

  /// Число из поля для API: «5.» → «5», «,5» → «0.5», пусто → «0».
  String _apiNum(TextEditingController c) => formatNumber(_num(c) ?? 0);

  /// Контур: только латиница и цифры, «125a» и «125A» — один номер.
  static String normalizeKontur(String v) =>
      v.replaceAll(RegExp(r'[^0-9a-zA-Z]'), '').toUpperCase();

  /// Ключ поля бэка → ключ поля формы (для подсветки и скролла).
  static const _apiToForm = {
    'garden_established_year': 'date',
    'kontur_number': 'kontur',
    'fruit_areas': 'fruit',
    'irrigation_area': 'tomchi_area',
    'irrigation_systems_count': 'tomchi_count',
    'investments': 'investment',
    'trellises': 'trellis',
    'reservoirs': 'reservoir',
    'deal_number': 'deal',
    'deal_date': 'deal',
    'deal_file': 'deal',
    'resolution_number': 'resolution',
    'resolution_date': 'resolution',
    'resolution_file': 'resolution',
    'images': 'photos',
    'types': 'type_choice',
    'empty_area_polygons': 'empty_area',
    'not_usable_area_polygons': 'not_usable_area',
  };

  /// Ключи участков приходят с индексом (`fruit_areas[1]`) — индекс
  /// отбрасываем, подсвечивается поле вида участка.
  static String? formFieldForApi(String? key) {
    if (key == null) return null;
    final base = key.replaceFirst(RegExp(r'\[\d+\].*$'), '');
    return _apiToForm[base] ?? base;
  }

  static final _percent = NumberFormat('0.0', 'uz');

  /// «17,3» — процент расхождения площадей.
  static String formatPercent(double v) => _percent.format(v);

  TextEditingController notUsableArea = TextEditingController();
  TextEditingController emptyArea = TextEditingController();
  TextEditingController dealNumberController = TextEditingController();
  TextEditingController resolutionNumberController = TextEditingController();
  // PDF выбирается сразу в create-форме, но грузится вместе с остальными
  // полями в одном multipart create-запросе (в отличие от edit, где
  // отдельный upload-запрос нужен — там плантация уже существует и
  // mobile-update JSON-only).
  String? dealFilePath;
  String? resolutionFilePath;
  DateTime? dealDate;
  DateTime? resolutionDate;

  // null — очистить: случайно выбранная дата иначе делает всю группу
  // «raqam/sana/fayl» обязательной без способа отказаться.
  void setDealDate(DateTime? date) {
    dealDate = date;
    _clearFieldError('deal');
    notifyListeners();
  }

  void setResolutionDate(DateTime? date) {
    resolutionDate = date;
    _clearFieldError('resolution');
    notifyListeners();
  }

  Future<String?> pickDocFile({required bool isDeal}) async {
    PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(
          type: FileType.custom, allowedExtensions: ['pdf']);
    } catch (e) {
      p.log("DetailVM: pickDocFile failed: $e");
      return "Faylni tanlab bölmadi. Qayta urinib köring";
    }
    final path = picked?.path;
    if (path == null) return null;
    if (!path.toLowerCase().endsWith('.pdf')) {
      return "Faqat PDF fayl tanlang";
    }
    // Сотни МБ ушли бы в multipart или в офлайн-очередь.
    final size = await File(path).length().catchError((_) => 0);
    if (size > 10 * 1024 * 1024) {
      return "Fayl hajmi 10 MB dan oşmasligi kerak";
    }
    if (isDeal) {
      dealFilePath = path;
    } else {
      resolutionFilePath = path;
    }
    _clearFieldError(isDeal ? 'deal' : 'resolution');
    notifyListeners();
    return null;
  }

  void clearDocFile({required bool isDeal}) {
    if (isDeal) {
      dealFilePath = null;
    } else {
      resolutionFilePath = null;
    }
    _clearFieldError(isDeal ? 'deal' : 'resolution');
    notifyListeners();
  }

  TextEditingController konturInputController = TextEditingController();
  TextEditingController tomchiSystemsArea = TextEditingController();
  TextEditingController tomchiSystemsCount = TextEditingController();
  TextEditingController investmentMahhalliyAmount = TextEditingController();
  TextEditingController investmentXorijiyAmount = TextEditingController();
  TextEditingController subsidiyaContract = TextEditingController();
  TextEditingController subsidiyaAmount = TextEditingController();
  TextEditingController trellisTemirInstalledArea = TextEditingController();
  TextEditingController trellisTemirCount = TextEditingController();
  TextEditingController trellisBetonInstalledArea = TextEditingController();
  TextEditingController trellisBetonCount = TextEditingController();
  TextEditingController reservoirsQoplamaliVolume = TextEditingController();
  TextEditingController reservoirsBetonliVolume = TextEditingController();

  // Списки для хранения нескольких резервуаров каждого типа
  final List<TextEditingController> reservoirsBetonliVolumes = [];
  final List<TextEditingController> reservoirsQoplamaliVolumes = [];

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

  // Имя поля (ключ бэка, напр. "plantation_type"), к которому относится
  // последняя ошибка сервера — используется UI для подсветки конкретного
  // инпута и автоскролла к нему, вместо общей error-снекбар без указания,
  // что именно чинить. Проверка собирает все ошибки сразу (поле → текст,
  // в порядке экрана); erroredField — первое из них, к нему скролл.
  String? erroredField;
  final Map<String, String> _fieldErrors = {};

  /// Сколько полей (с ключом на [prefix]) не прошло последнюю проверку.
  int errorCount([String prefix = '']) =>
      _fieldErrors.keys.where((k) => k.startsWith(prefix)).length;

  /// Текст ошибки под полем [field], если последняя проверка упала на нём.
  String? errorFor(String field) => _fieldErrors[field];

  /// Пользователь начал править поле с ошибкой — подсветку снимаем.
  void clearFieldError(String field) {
    if (!_fieldErrors.containsKey(field)) return;
    _clearFieldError(field);
    notifyListeners();
  }

  void _clearFieldError(String field) {
    _fieldErrors.remove(field);
    if (erroredField == field) erroredField = null;
  }

  /// Сбрасывает ошибки перед новой проверкой ([prefix] — только шторки).
  void _resetErrors([String prefix = '']) {
    _fieldErrors.removeWhere((k, _) => k.startsWith(prefix));
    erroredField = null;
  }

  /// Отмечает поле с ошибкой (первая ошибка поля остаётся) и возвращает
  /// текст.
  String _fail(String field, String message) {
    _fieldErrors.putIfAbsent(field, () => message);
    erroredField ??= field;
    notifyListeners();
    return message;
  }

  /// Текст первой ошибки последней проверки; null — ошибок нет.
  String? get _firstError =>
      erroredField == null ? null : _fieldErrors[erroredField];

  TextEditingController cultivatedArea = TextEditingController();
  TextEditingController sxema1 = TextEditingController();
  TextEditingController sxema2 = TextEditingController();
  double unumdorlikValue = 50;
  DateTime? _selectedDate;
  DateTime? _selectedDate2;
  DateTime? _selectedDate3;
  List<FruitModel> fruitList = [];
  List<FruitVarietyModel> fruitVerityList = [];
  List<FruitRootstocksModel> fruitRootList = [];
  FruitModel? selectedFruit;
  FruitVarietyModel? selectedFruitVariety;
  FruitRootstocksModel? selectedFruitRoot;
  final Map<int, File?> _imageFiles = {};
  final ImagePicker _picker = ImagePicker();
  // image_picker кидает PlatformException("already_active") при повторном
  // вызове pickImage() пока первый ещё не завершился — случается при
  // быстром двойном тапе на кнопку выбора фото, необрабатываемо через
  // обычный try/catch вокруг await (всплывает как fatal).
  bool _isPickerActive = false;
  // Слот, для которого открыта камера/галерея: пишется в черновик на
  // paused, чтобы после выгрузки ОС вернуть снимок в тот же слот.
  int? _pendingPickSlot;

  /// Снимок, потерянный при выгрузке приложения, возвращён из
  /// retrieveLostData при восстановлении черновика.
  bool lostPhotoRecovered = false;
  bool _isSpecialUser = false; // Флаг специального пользователя
  bool get isSpecialUser =>
      _isSpecialUser; // Геттер для проверки специального пользователя
  final switchTomchi = StateProvider<bool>((ref) => false);
  final switchFenced = StateProvider<bool>((ref) => false);
  final switchIsFertile = StateProvider<bool>((ref) => false);
  final switchSubsidiya = StateProvider<bool>((ref) => false);
  final switchEfficiency = StateProvider<bool>((ref) => false);
  final switchTrellis = StateProvider<bool>((ref) => false);
  final switchTrellisBeton = StateProvider<bool>((ref) => false);
  final switchTrellisTemir = StateProvider<bool>((ref) => false);
  final switchReservoir = StateProvider<bool>((ref) => false);
  final switchReservoirsBeton = StateProvider<bool>((ref) => false);
  final switchReservoirsQoplamali = StateProvider<bool>((ref) => false);
  final switchInvestmentXorjiy = StateProvider<bool>((ref) => false);
  final switchInvestmentMahhalliy = StateProvider<bool>((ref) => false);
  final switchIqtisodiy = StateProvider<bool>((ref) => false);
  TextEditingController economicInefficientAreaController =
      TextEditingController();
  DateTime? get selectedDate => _selectedDate;
  DateTime? get selectedDate2 => _selectedDate2;
  DateTime? get selectedDate3 => _selectedDate3;
  File? getImageFile(int cardId) => _imageFiles[cardId];

  /// Удаляет изображение по индексу
  void removeImage(int cardId) {
    _imageFiles.remove(cardId);
    notifyListeners();
  }

  bool isLoading = false;
  bool isLoading2 = false;
  List<FruitArea> selectedDetails = [];
  List<Subsidy> selectedSubsidy = [];
  List<String> konturNumbers = [];
  int farmerId = 0;
  int direction = 0;
  List<Coordinate> coordinates = [];
  double? polygonArea; // Площадь полигона в гектарах
  /// GPS-точка пользователя для user_location. null — точка недоступна,
  /// в этом случае на сервер ничего не отправляем (фейковые координаты
  /// портят историю точек).
  Map<String, double>? userLocation;

  /// Момент, когда GPS-точка была реально зафиксирована (рисование
  /// полигона), а не момент финального сабмита формы — тот может
  /// случиться много позже. Используется как collectedAt в QueueItem.
  DateTime? _collectedAt;
  TextEditingController tonnaController = TextEditingController();
  TextEditingController commentsController = TextEditingController();

  /// Текст ошибки последней отправки (только ошибки сохранения).
  String? errorMessage;

  /// Последняя отправка ушла в офлайн-очередь, а не на сервер.
  bool lastSubmitQueued = false;

  // ===== Draft persistence =====

  static const int _draftVersion = 1;

  /// Плоский снапшот UI-state для восстановления формы после kill
  /// процесса/paused. Не переиспользует Garden.toJson() — тот формат уже
  /// "схлопывает" switches в конкретные значения и однозначно не
  /// восстанавливается обратно в переключатели.
  Future<void> saveDraftSnapshot(WidgetRef ref) async {
    try {
      final data = <String, dynamic>{
        "v": _draftVersion,
        "user": userId,
        "farmer_id": farmerId,
        "coordinates": coordinates
            .map((c) => {"latitude": c.latitude, "longitude": c.longitude})
            .toList(),
        "user_location": userLocation,
        "collected_at": _collectedAt?.toIso8601String(),
        "polygon_area": polygonArea,
        "kontur_numbers": konturNumbers,
        "selected_date": _selectedDate?.toIso8601String(),
        "deal_date": dealDate?.toIso8601String(),
        "resolution_date": resolutionDate?.toIso8601String(),
        "deal_file_path": dealFilePath,
        "resolution_file_path": resolutionFilePath,
        "selected_details": selectedDetails.map(fruitAreaToDraft).toList(),
        ...subAreaDraft(),
        "selected_subsidy": selectedSubsidy.map((e) => e.toJson()).toList(),
        "controllers": {
          "dealNumber": dealNumberController.text,
          "resolutionNumber": resolutionNumberController.text,
          "konturInput": konturInputController.text,
          "notUsableArea": notUsableArea.text,
          "emptyArea": emptyArea.text,
          "tomchiSystemsArea": tomchiSystemsArea.text,
          "tomchiSystemsCount": tomchiSystemsCount.text,
          "investmentMahhalliyAmount": investmentMahhalliyAmount.text,
          "investmentXorijiyAmount": investmentXorijiyAmount.text,
          "subsidiyaContract": subsidiyaContract.text,
          "subsidiyaAmount": subsidiyaAmount.text,
          "trellisTemirInstalledArea": trellisTemirInstalledArea.text,
          "trellisTemirCount": trellisTemirCount.text,
          "trellisBetonInstalledArea": trellisBetonInstalledArea.text,
          "trellisBetonCount": trellisBetonCount.text,
          "cultivatedArea": cultivatedArea.text,
          "sxema1": sxema1.text,
          "sxema2": sxema2.text,
          "economicInefficientAreaController":
              economicInefficientAreaController.text,
          "tonnaController": tonnaController.text,
          "commentsController": commentsController.text,
        },
        "reservoirsBetonliVolumes":
            reservoirsBetonliVolumes.map((c) => c.text).toList(),
        "reservoirsQoplamaliVolumes":
            reservoirsQoplamaliVolumes.map((c) => c.text).toList(),
        "switches": {
          "switchTomchi": ref.read(switchTomchi),
          "switchFenced": ref.read(switchFenced),
          "switchIsFertile": ref.read(switchIsFertile),
          "switchSubsidiya": ref.read(switchSubsidiya),
          "switchEfficiency": ref.read(switchEfficiency),
          "switchTrellis": ref.read(switchTrellis),
          "switchTrellisBeton": ref.read(switchTrellisBeton),
          "switchTrellisTemir": ref.read(switchTrellisTemir),
          "switchReservoir": ref.read(switchReservoir),
          "switchReservoirsBeton": ref.read(switchReservoirsBeton),
          "switchReservoirsQoplamali": ref.read(switchReservoirsQoplamali),
          "switchInvestmentXorjiy": ref.read(switchInvestmentXorjiy),
          "switchInvestmentMahhalliy": ref.read(switchInvestmentMahhalliy),
          "switchIqtisodiy": ref.read(switchIqtisodiy),
        },
        "unumdorlik_value": unumdorlikValue,
        "selected_plantation_type": _selectedPlantationType,
        "selected_bog_type": _selectedBogType,
        "selected_issiqxona_type": _selectedIssiqxonaType,
        "selected_uzum_type": _selectedUzumType,
        "selected_bog_subtype": _selectedBogSubtype,
        "selected_yer_type": _selectedYerType,
        "image_files": _imageFiles.map(
          (cardId, file) => MapEntry(cardId.toString(), file?.path),
        ),
        "pending_pick_slot": _pendingPickSlot,
        "saved_at": DateTime.now().toIso8601String(),
      };
      await DraftStore.instance.writeCreateDraft(data);
    } catch (e) {
      p.log("DetailVM: saveDraftSnapshot failed: $e");
    }
  }

  /// Восстанавливает черновик, если он есть. Вызывается один раз при
  /// первом открытии формы (см. DetailPage _hasLoadedData guard) —
  /// НЕ перезаписывает уже переданные из карты farmerId/coordinates,
  /// если черновик relate к другому фермеру/участку.
  Future<bool> restoreDraftIfExists(WidgetRef ref) async {
    try {
      final data = await DraftStore.instance.readCreateDraft();
      if (data == null) return false;
      // Черновик другого пользователя или старого формата — удаляем.
      if (data["v"] != _draftVersion || data["user"] != userId) {
        await DraftStore.instance.clearCreateDraft();
        return false;
      }
      if ((data["farmer_id"] as int?) != farmerId) return false;

      // farmerId один и тот же не значит один и тот же участок — юзер
      // может создавать несколько плантаций подряд одному фермеру.
      // Сверяем нарисованный полигон черновика с текущим, иначе draft
      // от прошлой (уже сохранённой или брошенной) плантации подставится
      // в форму для совсем нового участка.
      final draftCoords = (data["coordinates"] as List<dynamic>? ?? [])
          .map((c) => c as Map<String, dynamic>)
          .toList();
      final sameArea = draftCoords.length == coordinates.length &&
          List.generate(coordinates.length, (i) {
            final lat = (draftCoords[i]["latitude"] as num).toDouble();
            final lng = (draftCoords[i]["longitude"] as num).toDouble();
            return lat == coordinates[i].latitude &&
                lng == coordinates[i].longitude;
          }).every((match) => match);
      if (!sameArea) {
        await _clearDraft();
        return false;
      }

      final controllers =
          Map<String, dynamic>.from(data["controllers"] as Map? ?? {});
      notUsableArea.text = controllers["notUsableArea"] as String? ?? "";
      emptyArea.text = controllers["emptyArea"] as String? ?? "";
      tomchiSystemsArea.text =
          controllers["tomchiSystemsArea"] as String? ?? "";
      tomchiSystemsCount.text =
          controllers["tomchiSystemsCount"] as String? ?? "";
      investmentMahhalliyAmount.text =
          controllers["investmentMahhalliyAmount"] as String? ?? "";
      investmentXorijiyAmount.text =
          controllers["investmentXorijiyAmount"] as String? ?? "";
      subsidiyaContract.text =
          controllers["subsidiyaContract"] as String? ?? "";
      subsidiyaAmount.text = controllers["subsidiyaAmount"] as String? ?? "";
      trellisTemirInstalledArea.text =
          controllers["trellisTemirInstalledArea"] as String? ?? "";
      trellisTemirCount.text =
          controllers["trellisTemirCount"] as String? ?? "";
      trellisBetonInstalledArea.text =
          controllers["trellisBetonInstalledArea"] as String? ?? "";
      trellisBetonCount.text =
          controllers["trellisBetonCount"] as String? ?? "";
      cultivatedArea.text = controllers["cultivatedArea"] as String? ?? "";
      sxema1.text = controllers["sxema1"] as String? ?? "";
      sxema2.text = controllers["sxema2"] as String? ?? "";
      economicInefficientAreaController.text =
          controllers["economicInefficientAreaController"] as String? ?? "";
      tonnaController.text = controllers["tonnaController"] as String? ?? "";
      commentsController.text =
          controllers["commentsController"] as String? ?? "";
      dealNumberController.text = controllers["dealNumber"] as String? ?? "";
      resolutionNumberController.text =
          controllers["resolutionNumber"] as String? ?? "";
      konturInputController.text = controllers["konturInput"] as String? ?? "";

      _selectedDate = DateTime.tryParse(data["selected_date"] as String? ?? "");
      dealDate = DateTime.tryParse(data["deal_date"] as String? ?? "");
      resolutionDate =
          DateTime.tryParse(data["resolution_date"] as String? ?? "");
      // Файл мог быть удалён ОС, пока приложение было выгружено.
      Future<String?> existing(String key) async {
        final path = data[key] as String?;
        return path != null && await File(path).exists() ? path : null;
      }

      dealFilePath = await existing("deal_file_path");
      resolutionFilePath = await existing("resolution_file_path");

      selectedDetails = [
        for (final m in (data["selected_details"] as List<dynamic>? ?? []))
          fruitAreaFromDraft(Map<String, dynamic>.from(m as Map)),
      ];
      restoreSubAreaDraft(data);
      selectedSubsidy = [
        for (final m in (data["selected_subsidy"] as List<dynamic>? ?? []))
          _subsidyFromDraft(Map<String, dynamic>.from(m as Map)),
      ];

      final switches =
          Map<String, dynamic>.from(data["switches"] as Map? ?? {});
      for (final (key, provider) in [
        ("switchTomchi", switchTomchi),
        ("switchFenced", switchFenced),
        ("switchIsFertile", switchIsFertile),
        ("switchSubsidiya", switchSubsidiya),
        ("switchEfficiency", switchEfficiency),
        ("switchTrellis", switchTrellis),
        ("switchTrellisBeton", switchTrellisBeton),
        ("switchTrellisTemir", switchTrellisTemir),
        ("switchReservoir", switchReservoir),
        ("switchReservoirsBeton", switchReservoirsBeton),
        ("switchReservoirsQoplamali", switchReservoirsQoplamali),
        ("switchInvestmentXorjiy", switchInvestmentXorjiy),
        ("switchInvestmentMahhalliy", switchInvestmentMahhalliy),
        ("switchIqtisodiy", switchIqtisodiy),
      ]) {
        ref.read(provider.notifier).state = switches[key] as bool? ?? false;
      }

      final betonVolumes =
          (data["reservoirsBetonliVolumes"] as List<dynamic>? ?? [])
              .cast<String>();
      for (var i = 0; i < betonVolumes.length; i++) {
        if (i >= reservoirsBetonliVolumes.length) addBetonReservoir();
        reservoirsBetonliVolumes[i].text = betonVolumes[i];
      }
      final qoplamaliVolumes =
          (data["reservoirsQoplamaliVolumes"] as List<dynamic>? ?? [])
              .cast<String>();
      for (var i = 0; i < qoplamaliVolumes.length; i++) {
        if (i >= reservoirsQoplamaliVolumes.length) addQoplamaliReservoir();
        reservoirsQoplamaliVolumes[i].text = qoplamaliVolumes[i];
      }

      unumdorlikValue = (data["unumdorlik_value"] as num?)?.toDouble() ?? 50;
      _selectedPlantationType = data["selected_plantation_type"] as int?;
      _selectedBogType = data["selected_bog_type"] as int?;
      _selectedIssiqxonaType = data["selected_issiqxona_type"] as int?;
      _selectedUzumType = data["selected_uzum_type"] as int?;
      _selectedBogSubtype = data["selected_bog_subtype"] as int?;
      _selectedYerType = data["selected_yer_type"] as int?;
      konturNumbers =
          (data["kontur_numbers"] as List<dynamic>? ?? []).cast<String>();

      final imageFilesMap =
          Map<String, dynamic>.from(data["image_files"] as Map? ?? {});
      for (final entry in imageFilesMap.entries) {
        final path = entry.value as String?;
        if (path != null && await File(path).exists()) {
          _imageFiles[int.parse(entry.key)] = File(path);
        }
      }
      syncPhotoSlots(ref, shift: false);
      await _recoverLostPhoto(ref, data["pending_pick_slot"] as int?);

      notifyListeners();
      return true;
    } catch (e) {
      p.log("DetailVM: restoreDraftIfExists failed: $e");
      return false;
    }
  }

  @visibleForTesting
  static Map<String, dynamic> fruitAreaToDraft(FruitArea f) => {
        ...f.toJson(),
        'fruit_name': f.fruitName,
        'variety_name': f.varietyName,
        'rootstock_name': f.rootstockName,
        'coordinates': f.coordinates?.map((c) => c.toJson()).toList(),
      };

  @visibleForTesting
  static FruitArea fruitAreaFromDraft(Map<String, dynamic> m) => FruitArea(
        fruit: m['fruit'] as int?,
        variety: m['variety'] as int?,
        rootstock: m['rootstock'] as int?,
        fruitName: m['fruit_name'] as String?,
        varietyName: m['variety_name'] as String?,
        rootstockName: m['rootstock_name'] as String?,
        plantedYear: m['planted_year'] as String?,
        plantedDate: m['planted_date'] as String?,
        area: (m['area'] as num?)?.toDouble(),
        schema: m['schema'] as String?,
        weight: (m['weight'] as num?)?.toDouble(),
        fenced: m['fenced'] as bool?,
        iqtisodiysamarasiz: m['iqtisodiy_samarasiz'] as bool?,
        economicInefficientArea:
            (m['economic_inefficient_area'] as num?)?.toDouble(),
        coordinates: SubAreaForm.coordinatesFromJson(m['coordinates']),
      );

  static Subsidy _subsidyFromDraft(Map<String, dynamic> m) => Subsidy(
        year: m['year'] as String?,
        contractNumber: m['contract_number'] as String?,
        direction: m['direction'] as int?,
        amount: (m['amount'] as num?)?.toDouble(),
        efficiency: m['efficiency'] as bool?,
      );

  // ===== Участки (GA-32) =====

  @override
  List<Coordinate> get subAreaContour => coordinates;

  @override
  double? get subAreaContourHa => polygonArea;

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
  String get subAreaZonesField => 'fruit';

  @override
  String subAreaFail(String field, String message) => _fail(field, message);

  @override
  void subAreaClearError(String field) => _clearFieldError(field);

  /// Пользователь сознательно ушёл с формы — черновик больше не нужен.
  Future<void> discardDraft() => _clearDraft();

  Future<void> _clearDraft() async {
    await DraftStore.instance.clearCreateDraft();
  }

  Future<bool> createPt(WidgetRef ref) async {
    // Защита от множественных вызовов
    if (postLoading) {
      debugPrint('createPt: Already in progress, ignoring duplicate call');
      return false;
    }
    // districtId по умолчанию 0: офлайн такая запись ушла бы в очередь и
    // молча отклонилась сервером уже после синхронизации.
    if (districtId <= 0) {
      errorMessage = "Hudud maʼlumoti topilmadi, qayta kiring";
      notifyListeners();
      return false;
    }

    postLoading = true;
    lastSubmitQueued = false;
    errorMessage = null;
    _resetErrors();
    notifyListeners();
    late String tomchiArea;
    late String tomchiCount;
    late String investmentMahhalliy;
    late String investmentXorjiy;
    List<Subsidy> mockSubsidies = [];
    List<Trellis> mockTrellises = [];
    List<Reservoir> mockReservoir = [];
    List<Investment> mockInvestments = [];
    List<FruitArea> mockFruitArea = [];
    final bool isTomchilab = ref.read(switchTomchi);
    final bool isUnumdormi = ref.read(switchIsFertile);
    final bool isInvestmentMahhalliy = ref.read(switchInvestmentMahhalliy);
    final bool isInvestmentXorijiy = ref.read(switchInvestmentXorjiy);
    final bool isSubsidiya = ref.read(switchSubsidiya);
    final bool isShpaller = ref.read(switchTrellis);
    final bool isShpallerTemir = ref.read(switchTrellisTemir);
    final bool isShpallerBeton = ref.read(switchTrellisBeton);
    final bool hovuz = ref.read(switchReservoir);
    final bool hovuzBeton = ref.read(switchReservoirsBeton);
    final bool hovuzQoplamali = ref.read(switchReservoirsQoplamali);

    // Tomchi tizimi
    if (isTomchilab) {
      tomchiArea = _apiNum(tomchiSystemsArea);
      tomchiCount = tomchiSystemsCount.text.trim();
    } else {
      tomchiArea = "0";
      tomchiCount = "0";
    }
    // Investitsiya qiymatlari: butun sonlar, maskani olib tashlaymiz
    String digitsOnly(String v) => v.replaceAll(RegExp(r'[^0-9]'), '');
    investmentMahhalliy = isInvestmentMahhalliy
        ? digitsOnly(investmentMahhalliyAmount.text.trim())
        : "0";
    investmentXorjiy = isInvestmentXorijiy
        ? digitsOnly(investmentXorijiyAmount.text.trim())
        : "0";
    mockInvestments = [
      if (isInvestmentMahhalliy)
        Investment(
          investType: "1",
          investmentAmount: (int.tryParse(investmentMahhalliy) ?? 0).toDouble(),
        ),
      if (isInvestmentXorijiy)
        Investment(
          investType: "2",
          investmentAmount: (int.tryParse(investmentXorjiy) ?? 0).toDouble(),
        ),
    ];
    // Subsidiya ro'yxati
    if (isSubsidiya) {
      mockSubsidies = selectedSubsidy.map((dateil) {
        return Subsidy(
          year: dateil.year,
          contractNumber: dateil.contractNumber,
          direction: dateil.direction,
          amount: dateil.amount,
          efficiency: dateil.efficiency,
        );
      }).toList();
    }

    // Shpaller logikasi
    if (isShpaller) {
      if (isShpallerTemir) {
        mockTrellises.add(
          Trellis(
            trellisType: 1,
            trellisCount: int.tryParse(trellisTemirCount.text.trim()) ?? 0,
            trellisInstalledArea: _num(trellisTemirInstalledArea) ?? 0.0,
          ),
        );
      }
      if (isShpallerBeton) {
        mockTrellises.add(
          Trellis(
            trellisType: 2,
            trellisCount: int.tryParse(trellisBetonCount.text.trim()) ?? 0,
            trellisInstalledArea: _num(trellisBetonInstalledArea) ?? 0.0,
          ),
        );
      }
    }
    // Hovuz logikasi - используем списки для поддержки нескольких резервуаров.
    if (hovuz) {
      if (hovuzBeton) {
        // Инициализируем список, если он пуст
        if (reservoirsBetonliVolumes.isEmpty) {
          initializeReservoirs();
        }
        // Добавляем все бетонные резервуары
        for (final controller in reservoirsBetonliVolumes) {
          final volume = _num(controller) ?? 0;
          if (volume > 0) {
            mockReservoir.add(Reservoir(
              reservoirType: "1",
              reservoirVolume: volume,
            ));
          }
        }
      }
      if (hovuzQoplamali) {
        // Инициализируем список, если он пуст
        if (reservoirsQoplamaliVolumes.isEmpty) {
          initializeReservoirs();
        }
        // Добавляем все покрытые резервуары
        for (final controller in reservoirsQoplamaliVolumes) {
          final volume = _num(controller) ?? 0;
          if (volume > 0) {
            mockReservoir.add(
              Reservoir(
                reservoirType: "2",
                reservoirVolume: volume,
              ),
            );
          }
        }
      }
    }

    mockFruitArea = selectedDetails.where((d) => d.fruit != null).map((detail) {
      return FruitArea(
        fruit: detail.fruit,
        variety: detail.variety,
        rootstock: detail.rootstock,
        plantedYear: detail.plantedYear,
        plantedDate: detail.plantedDate,
        area: detail.area,
        schema: detail.schema,
        weight: detail.weight,
        fenced: detail.fenced,
        iqtisodiysamarasiz: detail.iqtisodiysamarasiz,
        economicInefficientArea: detail.economicInefficientArea,
        coordinates: detail.coordinates,
      );
    }).toList();

    var mockGarden = Garden(
      gardenEstablishedYear: "${_selectedDate?.year.toString() ?? 0}",
      district: "$districtId",
      farmer: "$farmerId",
      emptyArea: _apiNum(emptyArea),
      irrigationArea: tomchiArea,
      fertilityScore: unumdorlikValue.toString(),
      landType: selectedYerType.toString(),
      notUsableArea: _apiNum(notUsableArea),
      irrigationSystemsCount: tomchiCount,
      isFertile: isUnumdormi,
      types: Types(
        plantationType: selectedPlantationType,
        typeChoice: selectedPlantationType == 1
            ? selectedBogType
            : selectedPlantationType == 2
                ? selectedUzumType
                : selectedPlantationType == 3
                    ? selectedIssiqxonaType
                    : null,
        subtype: selectedPlantationType == 1 ? selectedBogSubtype : null,
      ),
      investments: mockInvestments,
      coordinates: coordinates,
      subsidies: mockSubsidies,
      trellises: mockTrellises,
      reservoirs: mockReservoir,
      fruitAreas: mockFruitArea,
      emptyAreaPolygon: emptyAreaPolygon,
      notUsableAreaPolygon: notUsableAreaPolygon,
      dealNumber: dealNumberController.text.trim(),
      dealDate:
          dealDate != null ? DateFormat('yyyy-MM-dd').format(dealDate!) : null,
      resolutionNumber: resolutionNumberController.text.trim(),
      resolutionDate: resolutionDate != null
          ? DateFormat('yyyy-MM-dd').format(resolutionDate!)
          : null,
    );
    final jsonData = mockGarden.toJson();
    // Send kontur numbers as-is (alphanumeric), already sanitized by input formatter
    jsonData['kontur_number'] = konturNumbers;
    // Убеждаемся, что comments не отправляется в теле запроса создания плантации
    // Комментарий будет отправлен отдельным запросом после создания
    jsonData.remove('comments');
    jsonData.remove('moderation_comment');
    // user_location НЕ кладём в multipart: create-endpoint игнорирует
    // bracket-нотацию (проверено: 201, но user_locations пуст). Точка
    // досылается отдельным JSON PATCH после успешного создания.
    // По порядку слотов: после сдвигов порядок вставки в map другой.
    final images = [
      for (final slot in _imageFiles.keys.toList()..sort())
        if (_imageFiles[slot] case final file?) file.path,
    ];
    final namedFiles = <String, String>{
      if (dealFilePath != null) 'deal_file': dealFilePath!,
      if (resolutionFilePath != null) 'resolution_file': resolutionFilePath!,
    };

    // Один ключ идемпотентности на отправку формы: и для онлайн-запроса,
    // и как id записи очереди, если отправка уйдёт в офлайн.
    final submitId = const Uuid().v4();
    try {
      // Нет сети — не пытаемся отправить, сразу кладём в офлайн-очередь.
      // GPS/antifraud-проверка уже прошла раньше, на этапе рисования
      // полигона (validateCoordinatesWithLimit) — здесь userLocation уже
      // готов, повторной проверки не требуется.
      final isOnline = await NetworkUtils.hasInternetConnection();
      if (!isOnline) {
        return await _enqueueAndReportOffline(
            ref, submitId, jsonData, images, namedFiles);
      }

      final response = await _appRepositoryImpl.postCreatePlantationWithImages(
          body: jsonData,
          image: images,
          namedFiles: namedFiles.isEmpty ? null : namedFiles,
          idempotencyKey: submitId);
      if (response.statusCode == 200 || response.statusCode == 201) {
        // ID созданной плантации нужен и для user_location, и для комментария
        dynamic responseData = response.data;
        if (responseData is String) {
          try {
            responseData = jsonDecode(responseData);
          } catch (e) {
            p.log("⚠️ DetailVM: Failed to parse responseData as JSON: $e");
          }
        }
        final int? createdId = responseData is Map<String, dynamic>
            ? responseData['id'] as int?
            : null;

        // Досылаем GPS-точку отдельным JSON PATCH: create-endpoint принимает
        // только multipart и теряет user_location. Best-effort — ошибка
        // отправки точки не должна ломать основной флоу.
        final loc = userLocation;
        if (createdId != null && loc != null) {
          unawaited(_appRepositoryImpl.sendUserLocation(
            plantationId: createdId,
            latitude: loc['latitude']!,
            longitude: loc['longitude']!,
          ));
        }

        // Если был введен комментарий, добавляем его после создания плантации
        final rawCommentsText = commentsController.text.trim();
        if (rawCommentsText.isNotEmpty) {
          // Санитизация комментария для защиты от XSS
          final commentsText =
              SanitizationUtils.sanitizeComment(rawCommentsText);
          try {
            final plantationId = createdId;

            if (plantationId != null) {
              final commentResponse =
                  await _appRepositoryImpl.addPlantationComment(
                plantationId: plantationId,
                body: commentsText,
                isModeration:
                    false, // Явно указываем, что это обычный комментарий при создании
              );
              p.log(
                  "📥 DetailVM: Comment response status: ${commentResponse.statusCode}");
              if (commentResponse.statusCode != 200 &&
                  commentResponse.statusCode != 201) {
                p.log(
                    "⚠️ DetailVM: Failed to add comment (status: ${commentResponse.statusCode}), but plantation was created");
              } else {
                p.log("✅ DetailVM: Comment added successfully");
                // Проверяем, не дублируется ли комментарий в moderation_comment
                if (commentResponse.data is Map<String, dynamic>) {
                  final responseData =
                      commentResponse.data as Map<String, dynamic>;
                  if (responseData.containsKey('moderation_comment')) {
                    final modComments = responseData['moderation_comment'];
                    if (modComments is List && modComments.isNotEmpty) {
                      p.log(
                          "⚠️ DetailVM: WARNING - Comment was duplicated in moderation_comment by server!");
                      p.log(
                          "⚠️ DetailVM: This is a server-side issue - server automatically syncs comments to moderation_comment");
                    }
                  }
                }
              }
            } else {
              p.log(
                  "⚠️ DetailVM: Could not extract plantation ID from response to add comment. Response data: $responseData");
            }
          } catch (e, stackTrace) {
            p.log("⚠️ DetailVM: Error adding comment: $e");
            p.log("⚠️ DetailVM: Stack trace: $stackTrace");
            // Не прерываем процесс, плантация уже создана
          }
        }
        await _clearDraft();
        return true;
      } else {
        // Единый парсер покрывает все известные форматы ошибок с бэка
        // (error/message/non_field_errors/__all__/field-level) — раньше
        // 400 и остальные статусы (включая 500) разбирались отдельными
        // копипаст-ветками, каждая покрывала свой неполный набор
        // форматов; __all__ (реальный формат "Для данного типа нет
        // подтипов") не парсился нигде, юзер видел только generic текст.
        p.log("Response Data: ${response.data}");

        // subsidies — специфичная для create-формы ошибка с отдельным
        // UX-текстом, не generic полем ошибки.
        // Обрыв сети репозиторий бросает исключением — его ловит catch ниже.
        final data = response.data;
        if (data is Map && data['subsidies'] != null) {
          errorMessage =
              "Subsidiya şartnoma raqami notöğri yoki oldin röyxatdan ötgan";
          _fail('subsidy', errorMessage!);
          return false;
        }

        errorMessage = ApiErrorParser.parse(
          response.data,
          fallback: response.statusCode == 400
              ? "Yaratişda xatolik yuz berdi"
              : "Server bilan boğliq muammo yuz berdi",
        );
        final field =
            formFieldForApi(ApiErrorParser.parseFieldName(response.data));
        if (field != null) _fail(field, errorMessage!);
        p.log(
            "Something went wrong: ${response.statusCode}, error: $errorMessage, field: $erroredField");
        return false;
      }
    } catch (e) {
      // В очередь — только если запрос точно не дошёл (соединение не
      // установлено): создание не идемпотентно, а Idempotency-Key бэкенд
      // пока не учитывает. Таймаут ответа и обрыв посреди запроса — сервер
      // мог уже создать плантацию, очередь дала бы дубль: показываем
      // ошибку, решает пользователь.
      if (UploadQueueService.isNetworkError(e)) {
        try {
          return await _enqueueAndReportOffline(
              ref, submitId, jsonData, images, namedFiles);
        } catch (enqueueError) {
          p.log("Failed to enqueue after network error: $enqueueError");
        }
      }
      errorMessage = "Maʼlumotlarni yuborib bölmadi. Qayta urinib köring";
      p.log("Error: ${e.toString()}");
      return false;
    } finally {
      postLoading = false;
      notifyListeners();
    }
  }

  /// Кладёт уже собранный body/фото в офлайн-очередь и возвращает `true`
  /// (трактуется как успех с UI-меткой "поставлено в очередь"). Общий
  /// путь для pre-flight (нет сети до попытки) и catch (сеть оборвалась
  /// во время запроса) веток — оба ведут к одному и тому же результату.
  Future<bool> _enqueueAndReportOffline(
    WidgetRef ref,
    String submitId,
    Map<String, dynamic> jsonData,
    List<String> images,
    Map<String, String> namedFiles,
  ) async {
    // Файлы договора и комментарий раньше в очередь не попадали и
    // терялись при офлайн-создании.
    final rawComment = commentsController.text.trim();
    await ref.read(uploadQueueServiceProvider).enqueueCreate(
          id: submitId,
          farmerId: farmerId,
          requestBody: jsonData,
          userLocation: userLocation,
          imagePaths: images,
          namedFilePaths: namedFiles,
          comment: rawComment.isEmpty
              ? null
              : SanitizationUtils.sanitizeComment(rawComment),
          collectedAt: _collectedAt,
          // Без метки все офлайн-создания в очереди — «Yangi plantatsiya».
          displayLabel: polygonArea == null
              ? "Fermer #$farmerId"
              : "Fermer #$farmerId · ${formatHectares(polygonArea!)}",
        );
    await _clearDraft();
    lastSubmitQueued = true;
    return true;
  }

  void addKonturNumber() {
    final value = normalizeKontur(konturInputController.text);
    if (value.isEmpty) return;
    if (konturNumbers.contains(value)) {
      _fail('kontur', "Bu kontur raqami allaqaçon qöşilgan");
      return;
    }
    konturNumbers.add(value);
    konturInputController.clear();
    _clearFieldError('kontur');
    notifyListeners();
  }

  void removeKonturAt(int index) {
    if (index < 0 || index >= konturNumbers.length) return;
    konturNumbers.removeAt(index);
    notifyListeners();
  }

  /// Число из поля: запятая = точка; null — пусто или не число.
  double? _num(TextEditingController c) =>
      double.tryParse(_norm(c.text.replaceAll(' ', '')));

  /// Обязательное число > 0 (площадь, объём, количество, сумма с
  /// разрядами). Возвращает текст ошибки и подсвечивает [field].
  String? _requirePositive(
      String field, TextEditingController c, String missing) {
    if (c.text.trim().isEmpty) return _fail(field, missing);
    final v = _num(c);
    if (v == null) return _fail(field, "Son notöğri kiritilgan");
    if (v <= 0) return _fail(field, "Qiymat 0 dan katta bölişi kerak");
    return null;
  }

  /// Площадь полигона и сумма введённых площадей расходятся больше чем на
  /// 15 % — возвращает процент расхождения, иначе null. Для живой
  /// подсказки на форме и для проверки при отправке.
  double? areaMismatchPercent(WidgetRef ref) {
    final poly = polygonArea;
    if (poly == null || poly <= 0) return null;
    final total = getTotalArea(ref);
    if (total <= 0) return null;
    final diff = ((poly - total).abs() / poly) * 100;
    return diff > 15.0 ? diff : null;
  }

  /// Проверка формы перед отправкой. Подсвечивает все поля с ошибкой
  /// ([errorFor]), [erroredField] — первое из них (к нему скролл).
  /// Возвращает текст первой ошибки.
  String? validateFields(WidgetRef ref) {
    _resetErrors();
    // Набранный, но не добавленный кнопкой контур тоже учитываем
    // (уже добавленный такой же — просто убираем из поля).
    final pendingKontur = normalizeKontur(konturInputController.text);
    if (pendingKontur.isNotEmpty && !konturNumbers.contains(pendingKontur)) {
      konturNumbers.add(pendingKontur);
    }
    konturInputController.clear();

    final isTomchiEnabled = ref.read(switchTomchi);
    final isSubsidiya = ref.read(switchSubsidiya);
    final isShpaller = ref.read(switchTrellis);
    final isShpallerTemir = ref.read(switchTrellisTemir);
    final isShpallerBeton = ref.read(switchTrellisBeton);
    final isReservoir = ref.read(switchReservoir);
    final isReservoirBeton = ref.read(switchReservoirsBeton);
    final isReservoirQoplamali = ref.read(switchReservoirsQoplamali);
    final isInvestXorijiy = ref.read(switchInvestmentXorjiy);
    final isInvestMahalliy = ref.read(switchInvestmentMahhalliy);

    // Порядок проверок = порядок блоков на экране. Проверяем всё сразу,
    // у поля остаётся первая ошибка.
    if (_selectedDate == null) {
      _fail('date', "Boğ barpo etilgan yilni tanlang");
    }
    if (selectedPlantationType == null) {
      _fail('plantation_type', 'Plantatsiya turini tanlang');
    }
    if (selectedPlantationType == 1 && selectedBogType == null) {
      _fail('type_choice', "Boğ turini tanlang");
    }
    // Как в edit_vm: без подтипа интенсивный сад потом не сохранить в правке.
    if (selectedPlantationType == 1 &&
        selectedBogType == 1 &&
        selectedBogSubtype == null) {
      _fail('subtype', 'Intensiv boğ turini tanlang');
    }
    if (selectedPlantationType == 2 && selectedUzumType == null) {
      _fail('type_choice', 'Uzumzor turini tanlang');
    }
    if (selectedPlantationType == 3 && selectedIssiqxonaType == null) {
      _fail('type_choice', 'Issiqxona turini tanlang');
    }
    if (selectedYerType == null) {
      _fail('land_type', 'Yer turini tanlang');
    }

    final notUsable = _num(notUsableArea);
    if (notUsable == null) {
      _fail('not_usable_area',
          "Foydalanişga yaroqsiz maydonni kiriting (bölmasa 0)");
    } else if (notUsable < 0) {
      _fail('not_usable_area', "Maydon manfiy bölişi mumkin emas");
    }
    final empty = _num(emptyArea);
    if (empty == null) {
      _fail('empty_area', "Oçiq maydonni kiriting (bölmasa 0)");
    } else if (empty < 0) {
      _fail('empty_area', "Maydon manfiy bölişi mumkin emas");
    }
    final subAreas = validateAllSubAreas();
    if (subAreas != null) _fail(subAreas.$1, subAreas.$2);

    // Shartnoma/qaror: raqam, sana, fayl — uchtasi bir guruh. Birortasi
    // to'ldirilgan bo'lsa, qolgan ikkitasi ham majburiy.
    final dealNumberFilled = dealNumberController.text.trim().isNotEmpty;
    if (dealNumberFilled || dealDate != null || dealFilePath != null) {
      if (!dealNumberFilled) {
        _fail('deal', 'Şartnoma raqamini kiriting');
      }
      if (dealDate == null) _fail('deal', 'Şartnoma sanasini tanlang');
      if (dealFilePath == null) {
        _fail('deal', 'Şartnoma faylini (PDF) tanlang');
      }
    }
    final resolutionNumberFilled =
        resolutionNumberController.text.trim().isNotEmpty;
    if (resolutionNumberFilled ||
        resolutionDate != null ||
        resolutionFilePath != null) {
      if (!resolutionNumberFilled) {
        _fail('resolution', 'Qaror raqamini kiriting');
      }
      if (resolutionDate == null) {
        _fail('resolution', 'Qaror sanasini tanlang');
      }
      if (resolutionFilePath == null) {
        _fail('resolution', 'Qaror faylini (PDF) tanlang');
      }
    }

    // Kontur raqami majburiy: kamida bitta qiymat bo'lishi shart
    if (konturNumbers.every((e) => e.trim().isEmpty)) {
      _fail('kontur', 'Kamida bitta kontur raqamini qöşing');
    }

    if (!isInvestXorijiy && !isInvestMahalliy) {
      _fail('investment',
          'Investitsiya turini tanlang: xorijiy yoki mahalliy (kamida bittasi)');
    }
    if (isInvestXorijiy) {
      _requirePositive('investment_xorijiy', investmentXorijiyAmount,
          'Xorijiy investitsiya miqdorini kiriting');
    }
    if (isInvestMahalliy) {
      _requirePositive('investment_mahalliy', investmentMahhalliyAmount,
          'Mahalliy investitsiya miqdorini kiriting');
    }

    if (isTomchiEnabled) {
      _requirePositive('tomchi_area', tomchiSystemsArea,
          "Tomçilab suğoriladigan maydonni kiriting");
      _requirePositive('tomchi_count', tomchiSystemsCount,
          "Tomçilab suğoriş tizimlari sonini kiriting");
    }

    if (isSubsidiya && selectedSubsidy.isEmpty) {
      _fail('subsidy', "Kamida bitta subsidiya qöşing");
    }
    // Без года сада сверять не с чем — ошибка уже у поля 'date'.
    final gardenYear = _selectedDate?.year ?? 0;
    if (isSubsidiya &&
        selectedSubsidy.any(
            (s) => (int.tryParse(s.year ?? '') ?? gardenYear) < gardenYear)) {
      _fail('subsidy',
          "Subsidiya yili boğ barpo etilgan yildan ($gardenYear) oldin bölişi mumkin emas");
    }
    if (isShpaller) {
      if (!isShpallerBeton && !isShpallerTemir) {
        _fail('trellis', 'Şpaller turini tanlang: temir yoki beton');
      }
      if (isShpallerTemir) {
        _requirePositive('trellis_temir_area', trellisTemirInstalledArea,
            'Temir şpaller maydonini kiriting');
        _requirePositive('trellis_temir_count', trellisTemirCount,
            'Temir şpaller sonini kiriting');
      }
      if (isShpallerBeton) {
        _requirePositive('trellis_beton_area', trellisBetonInstalledArea,
            'Beton şpaller maydonini kiriting');
        _requirePositive('trellis_beton_count', trellisBetonCount,
            'Beton şpaller sonini kiriting');
      }
    }
    if (isReservoir) {
      if (!isReservoirBeton && !isReservoirQoplamali) {
        _fail(
            'reservoir', 'Suv havzasi turini tanlang: betonli yoki qoplamali');
      }
      if (reservoirsBetonliVolumes.isEmpty ||
          reservoirsQoplamaliVolumes.isEmpty) {
        initializeReservoirs();
      }
      if (isReservoirBeton) {
        for (int i = 0; i < reservoirsBetonliVolumes.length; i++) {
          _requirePositive('reservoir_beton_$i', reservoirsBetonliVolumes[i],
              "Betonli suv havzasi hajmini kiriting (${i + 1})");
        }
      }
      if (isReservoirQoplamali) {
        for (int i = 0; i < reservoirsQoplamaliVolumes.length; i++) {
          _requirePositive(
              'reservoir_qoplamali_$i',
              reservoirsQoplamaliVolumes[i],
              "Qoplamali suv havzasi hajmini kiriting (${i + 1})");
        }
      }
    }
    if (selectedDetails.isEmpty) {
      _fail('fruit', "Kamida bitta meva maydonini qöşing");
    } else if (selectedDetails.any((d) =>
        (int.tryParse(d.plantedYear ?? '') ?? gardenYear) < gardenYear)) {
      _fail('fruit',
          "Meva ekilgan sana boğ barpo etilgan yildan ($gardenYear) oldin bölişi mumkin emas");
    }

    // Динамическая проверка фото: заполнен каждый обязательный слот,
    // а не только их число («Qöşimça rasm» не заменяет основной).
    if (firstMissingPhotoSlot(ref) case final slot?) {
      final min = calculateMinimumPhotosRequired(ref);
      _fail('photos',
          '«${getPhotoDescription(slot, ref)}» rasmini yuklang (hozir: ${requiredPhotoCount(ref)}/$min)');
    }

    // Площадь полигона и общая площадь плантации — расхождение не больше 15 %
    final diff = areaMismatchPercent(ref);
    if (diff != null) {
      _fail('area',
          "Poligon maydoni va kiritilgan maydon orasidagi farq 15% dan oşdi (${formatPercent(diff)}%). Maʼlumotlarni tekşiring.");
    }

    return _firstError;
  }

  /// Заполнено обязательных слотов: доп. фото их не заменяют, поэтому
  /// счётчик «n/min» считает только их.
  int requiredPhotoCount(WidgetRef ref) {
    final min = calculateMinimumPhotosRequired(ref);
    return [
      for (var i = 0; i < min; i++)
        if (_imageFiles[i] != null) i
    ].length;
  }

  /// Последний слот с фото, -1 — фото нет.
  int get lastPhotoSlot => _imageFiles.entries
      .where((e) => e.value != null)
      .fold(-1, (m, e) => e.key > m ? e.key : m);

  /// Первый обязательный слот без фото; null — все обязательные на месте.
  int? firstMissingPhotoSlot(WidgetRef ref) {
    final min = calculateMinimumPhotosRequired(ref);
    for (var i = 0; i < min; i++) {
      if (_imageFiles[i] == null) return i;
    }
    return null;
  }

  void addSelectedDetail(WidgetRef ref) {
    final isIqtisodiy = ref.read(switchIqtisodiy);
    p.log('[detail] addSelectedDetail: isIqtisodiy = $isIqtisodiy');
    // print('[detail] addSelectedDetail: isIqtisodiy = $isIqtisodiy');

    if (selectedFruit == null || selectedFruitVariety == null) {
      // print('[detail] addSelectedDetail: selectedFruit or selectedFruitVariety is null');
      return;
    }

    // Экономически неэффективная площадь
    if (isIqtisodiy) {
      // print('[detail] addSelectedDetail: Processing iqtisodiy mode');
      final econ = double.tryParse(economicInefficientAreaController.text
              .trim()
              .replaceAll(',', '.')) ??
          0.0;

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
        iqtisodiysamarasiz: true,
        economicInefficientArea: econ,
      );
      p.log('[detail] addSelectedDetail (iqtisodiy=true): ${fa.toJson()}');
      _putDetail(fa);
      resetFields(ref);
      return;
    }

    // Обычная посадка
    // print('[detail] addSelectedDetail: Processing normal mode');
    if (selectedDate2 != null &&
        cultivatedArea.text.isNotEmpty &&
        sxema1.text.isNotEmpty &&
        sxema2.text.isNotEmpty) {
      // print('[detail] addSelectedDetail: Normal mode validation passed');
      final year = selectedDate2!.year.toString();
      final fa = FruitArea(
        fruit: selectedFruit?.id,
        variety: selectedFruitVariety?.id,
        rootstock: selectedFruitRoot?.id,
        fruitName: selectedFruit?.name,
        varietyName: selectedFruitVariety?.name,
        rootstockName: selectedFruitRoot?.name,
        plantedYear: year,
        plantedDate: plantedDateForApi(selectedDate2!),
        area:
            double.tryParse(cultivatedArea.text.trim().replaceAll(',', '.')) ??
                0.0,
        schema: "${_apiNum(sxema1)}X${_apiNum(sxema2)}",
        weight: tonnaController.text.trim().isEmpty
            ? null
            : double.tryParse(
                    tonnaController.text.trim().replaceAll(',', '.')) ??
                0.0,
        fenced: ref.read(switchFenced),
        iqtisodiysamarasiz: false,
        coordinates: sheetPolygon,
      );
      p.log('[detail] addSelectedDetail (iqtisodiy=false): ${fa.toJson()}');
      _putDetail(fa);
      resetFields(ref);
    } else {
      // print('[detail] addSelectedDetail: Normal mode validation failed');
    }
  }

  /// Проверка шторки мевы: ошибка — под полем (ключи `sheet_*`).
  /// Порядок проверок = порядок полей в шторке сверху вниз.
  String? validateFruitSheet(bool isIqtisodiy) {
    _resetErrors('sheet_');
    const minArea = "Maydon kamida 0,1 ga bölişi kerak";
    if (isIqtisodiy) {
      final area = _num(economicInefficientAreaController);
      if (area == null || area < 0.1) _fail('sheet_econ', minArea);
    }
    if (selectedFruit == null) {
      _fail('sheet_fruit', "Meva turini tanlang");
    } else if (selectedFruitVariety == null) {
      _fail('sheet_variety', "Meva navini tanlang");
    }
    if (isIqtisodiy) return _firstError;
    final garden = _selectedDate;
    if (_selectedDate2 == null) {
      _fail('sheet_date', "Ekilgan sanani tanlang");
    } else if (garden != null && _selectedDate2!.year < garden.year) {
      _fail('sheet_date',
          "Ekilgan sana boğ barpo etilgan yildan (${garden.year}) oldin bölişi mumkin emas");
    }
    final area = _num(cultivatedArea);
    if (area == null || area < 0.1) {
      _fail('sheet_area', minArea);
    }
    if (tonnaController.text.trim().isNotEmpty &&
        _num(tonnaController) == null) {
      _fail('sheet_tonna', "Son notöğri kiritilgan");
    }
    _requirePositive('sheet_sxema1', sxema1, "Qator orasini kiriting");
    _requirePositive('sheet_sxema2', sxema2, "Tup orasini kiriting");
    return _firstError;
  }

  /// Проверка шторки субсидии: ошибка — под полем (ключи `sub_*`).
  String? validateSubsidySheet() {
    _resetErrors('sub_');
    // Та же сверка есть в validateFields: год сада могут поменять позже.
    final garden = _selectedDate;
    if (_selectedDate3 == null) {
      _fail('sub_year', "Subsidiya ajratilgan yilni tanlang");
    } else if (garden != null && _selectedDate3!.year < garden.year) {
      _fail('sub_year',
          "Subsidiya yili boğ barpo etilgan yildan (${garden.year}) oldin bölişi mumkin emas");
    }
    final contract = subsidiyaContract.text.trim().toUpperCase();
    if (contract.isEmpty) {
      _fail('sub_contract', "Subsidiya şartnoma raqamini kiriting");
    } else if (selectedSubsidy.any(
        (s) => (s.contractNumber ?? '').trim().toUpperCase() == contract)) {
      _fail('sub_contract', "Bu şartnoma raqami allaqaçon qöşilgan");
    }
    _requirePositive('sub_amount', subsidiyaAmount,
        "Ajratilgan subsidiya miqdorini kiriting");
    if (_selectedSubsidyType == null) {
      _fail('sub_type', "Subsidiya yönalişini tanlang");
    }
    return _firstError;
  }

  /// Ошибки шторок (`sheet_*`, `sub_*`) не должны дожить до следующего
  /// открытия.
  void _clearSheetError(String prefix) => _resetErrors(prefix);

  void addSubsidiyaList(WidgetRef ref) {
    selectedSubsidy.add(Subsidy(
      year: _selectedDate3?.year.toString() ?? "0",
      contractNumber: subsidiyaContract.text.trim(),
      amount: _num(subsidiyaAmount) ?? 0.0,
      direction: _selectedSubsidyType,
      efficiency: ref.read(switchEfficiency),
    ));
    _clearFieldError('subsidy');
    resetSubsidy(ref);
  }

  void resetSubsidy(WidgetRef ref) {
    _selectedDate3 = null;
    subsidiyaContract.clear();
    subsidiyaAmount.clear();
    _selectedSubsidyType = null;
    // Новая субсидия не наследует «samarali» прошлой.
    ref.read(switchEfficiency.notifier).state = false;
    _clearSheetError('sub_');
    notifyListeners();
  }

  /// Индекс мевали майдона, который правится в шторке; null — добавление.
  int? editingDetailIndex;

  /// Новая мева — в конец списка, правка — на месте (фото слота остаётся).
  void _putDetail(FruitArea fa) {
    final i = editingDetailIndex;
    if (i == null || i >= selectedDetails.length) {
      _insertDetail(selectedDetails.length, fa);
      return;
    }
    selectedDetails[i] = fa;
    notifyListeners();
  }

  /// Заполняет шторку мевали майдоном [index] для правки. Справочники
  /// догружаются уже при открытой шторке; закрыли её или выбрали другую
  /// меву — результат загрузки не подставляем.
  Future<void> prefillDetail(int index, WidgetRef ref) async {
    if (index < 0 || index >= selectedDetails.length) return;
    final fa = selectedDetails[index];
    _resetFieldsInternal();
    editingDetailIndex = index;
    resetSheetSubArea(fa.coordinates);
    final iqtisodiy = fa.iqtisodiysamarasiz == true;
    ref.read(switchIqtisodiy.notifier).state = iqtisodiy;
    ref.read(switchFenced.notifier).state = !iqtisodiy && fa.fenced == true;
    if (iqtisodiy) {
      economicInefficientAreaController.text =
          _fieldNum(fa.economicInefficientArea);
    } else {
      _selectedDate2 = plantedDateFromApi(
          fa.plantedDate, int.tryParse(fa.plantedYear ?? ''));
      cultivatedArea.text = _fieldNum(fa.area);
      if (fa.weight != null) tonnaController.text = _fieldNum(fa.weight);
      final parts = (fa.schema ?? '').split('X');
      if (parts.length == 2) {
        sxema1.text = parts[0].replaceAll('.', ',');
        sxema2.text = parts[1].replaceAll('.', ',');
      }
    }
    notifyListeners();

    if (fruitList.isEmpty) await getFruit();
    if (editingDetailIndex != index) return;
    final fruit = fruitList.where((f) => f.id == fa.fruit).firstOrNull;
    if (fruit == null) return;
    selectedFruit = fruit;
    await loadFruitDetails(fruit);
    if (editingDetailIndex != index || selectedFruit != fruit) return;
    selectedFruitVariety =
        fruitVerityList.where((v) => v.id == fa.variety).firstOrNull;
    selectedFruitRoot =
        fruitRootList.where((r) => r.id == fa.rootstock).firstOrNull;
    notifyListeners();
  }

  void _resetFieldsInternal() {
    editingDetailIndex = null;
    resetSheetSubArea(null);
    // Ошибки шторки не переезжают в шторку другой зоны.
    _fieldErrors.removeWhere((k, _) => k.startsWith('sheet_'));
    selectedFruit = null;
    selectedFruitVariety = null;
    selectedFruitRoot = null;
    _selectedDate2 = null;
    cultivatedArea.clear();
    sxema1.clear();
    sxema2.clear();
    tonnaController.clear();
    economicInefficientAreaController.clear();
    _clearSheetError('sheet_');
    notifyListeners();
  }

  void resetFields(WidgetRef ref) {
    _resetFieldsInternal();
    ref.read(switchIqtisodiy.notifier).state = false;
    ref.read(switchFenced.notifier).state = false;
  }

  /// Загрузить информацию о пользователе (isSpecialUser) из storage
  Future<void> loadUserInfo() async {
    _isSpecialUser =
        await AppStorage.$readBool(key: StorageKey.isSpecialUser) ?? false;
    p.log('🔍 Loaded isSpecialUser: $_isSpecialUser');
  }

  /// Источник фото: обычным пользователям — сразу камера, специальным
  /// — выбор «Kamera»/«Galereya».
  Future<void> showImagePicker(BuildContext context, int cardId) async {
    await loadUserInfo();
    if (!context.mounted) return;
    if (!_isSpecialUser) {
      await pickImage(
          cardId: cardId, source: ImageSource.camera, context: context);
      return;
    }

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Kameradan oliş'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galereyadan tanlaş'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );

    if (source != null && context.mounted) {
      await pickImage(cardId: cardId, source: source, context: context);
    }
  }

  /// Выбрать изображение из галереи
  Future<void> pickImageFromGallery(int cardId, {BuildContext? context}) async {
    await pickImage(
        cardId: cardId, source: ImageSource.gallery, context: context);
  }

  /// Сфотографировать изображение
  Future<void> pickImageFromCamera(int cardId, {BuildContext? context}) async {
    await pickImage(
        cardId: cardId, source: ImageSource.camera, context: context);
  }

  /// Calculates minimum required photos based on plantation type, fruits count, and land type
  ///
  /// Logic:
  /// - Base: 1 photo for any plantation
  /// - +1 photo for each added fruit
  /// - +1 photo if land type is Lalmi (unirrigated/yaroqsiz)
  int calculateMinimumPhotosRequired([WidgetRef? ref]) {
    int minPhotos = 1; // Base photo for plantation

    // Add 1 photo for each fruit
    minPhotos += selectedDetails.length;

    // Add 1 photo if land type is Lalmi (1 = yaroqsiz/unirrigated)
    if (selectedYerType == 1) {
      minPhotos += 1;
    }

    // Add 1 photo if ochiq maydon (empty field) is greater than 0
    // If value is 0, no photo required. If value >= 0.1, photo is required
    final emptyAreaValue = double.tryParse(_norm(emptyArea.text.trim())) ?? 0.0;
    if (emptyAreaValue > 0) {
      minPhotos += 1;
    }

    // Add 1 photo if tomchilab sug'orish (drip irrigation) is enabled
    if (ref != null) {
      final isTomchiEnabled = ref.read(switchTomchi);
      if (isTomchiEnabled) {
        minPhotos += 1;
      }

      // Add 1 photo if shpaller (trellis) is enabled
      final isShpaller = ref.read(switchTrellis);
      if (isShpaller) {
        minPhotos += 1;
      }

      // Add 1 photo if suv havzasi (reservoir) is enabled
      final isReservoir = ref.read(switchReservoir);
      if (isReservoir) {
        minPhotos += 1;
      }
    }

    return minPhotos;
  }

  /// Возвращает описание того, что нужно сфотографировать для указанного индекса фото
  String getPhotoDescription(int index, [WidgetRef? ref]) {
    int currentIndex = 0;

    // Фото 0: Asosiy plantatsiya
    if (index == currentIndex) {
      return "Asosiy plantatsiya";
    }
    currentIndex++;

    // Фото 1, 2, 3...: Фрукты
    for (int i = 0; i < selectedDetails.length; i++) {
      if (index == currentIndex) {
        final fruitName = selectedDetails[i].fruitName ?? "Meva";
        return fruitName;
      }
      currentIndex++;
    }

    // Фото для Lalmi (если применимо)
    if (selectedYerType == 1) {
      if (index == currentIndex) {
        return "Lalmi maydon";
      }
      currentIndex++;
    }

    // Фото для Ochiq maydon (если применимо)
    final emptyAreaValue = double.tryParse(_norm(emptyArea.text.trim())) ?? 0.0;
    if (emptyAreaValue > 0) {
      if (index == currentIndex) {
        return "Oçiq maydon";
      }
      currentIndex++;
    }

    // Фото для Tomchi (если применимо)
    if (ref != null) {
      final isTomchiEnabled = ref.read(switchTomchi);
      if (isTomchiEnabled) {
        if (index == currentIndex) {
          return "Tomçilab suğoriş";
        }
        currentIndex++;
      }

      // Фото для Shpaller (если применимо)
      final isShpaller = ref.read(switchTrellis);
      if (isShpaller) {
        if (index == currentIndex) {
          return "Şpaller";
        }
        currentIndex++;
      }

      // Фото для Suv havzasi (если применимо)
      final isReservoir = ref.read(switchReservoir);
      if (isReservoir) {
        if (index == currentIndex) {
          return "Suv havzasi";
        }
        currentIndex++;
      }
    }

    // Если индекс выходит за пределы требуемых фото, возвращаем общее описание
    return "Qöşimça rasm";
  }

  /// Android может выгрузить приложение, пока открыта камера: снимок
  /// тогда отдаёт только retrieveLostData. Кладём его в слот, для которого
  /// открывали камеру, иначе в первый пустой.
  Future<void> _recoverLostPhoto(WidgetRef ref, int? slot) async {
    lostPhotoRecovered = false;
    if (!Platform.isAndroid) return;
    try {
      final lost = await _picker.retrieveLostData();
      final file = lost.file;
      if (lost.isEmpty ||
          file == null ||
          !Utils.isValidImageFormat(file.path)) {
        return;
      }
      final target = (slot != null && _imageFiles[slot] == null)
          ? slot
          : firstMissingPhotoSlot(ref) ?? lastPhotoSlot + 1;
      final stablePath = await UploadQueueStore.instance
          .copyToStableDir(file.path, prefix: 'create_${target}_');
      _imageFiles[target] = File(stablePath);
      lostPhotoRecovered = true;
    } catch (e) {
      p.log("DetailVM: retrieveLostData failed: $e");
    }
  }

  /// Основной метод для выбора изображения
  Future<void> pickImage({
    required int cardId,
    required ImageSource source,
    BuildContext? context,
  }) async {
    if (_isPickerActive) return;
    _isPickerActive = true;
    _pendingPickSlot = cardId;
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (pickedFile == null) return;

      // Валидация формата изображения
      if (!Utils.isValidImageFormat(pickedFile.path)) {
        if (context != null && context.mounted) {
          AppSnackBar.error(context,
              message:
                  "Faqat JPEG yoki JPG formatidagi rasmlar qabul qilinadi");
        }
        return;
      }

      // Копируем в стабильную app-owned директорию: путь image_picker
      // (особенно с камеры на некоторых Android-устройствах) не гарантированно
      // переживает paused/kill, пока юзер ходит по плантации фотографировать.
      final stablePath = await UploadQueueStore.instance
          .copyToStableDir(pickedFile.path, prefix: 'create_${cardId}_');
      _imageFiles[cardId] = File(stablePath);
      _clearFieldError('photos');
      notifyListeners();
    } on PlatformException catch (e) {
      // Без catch ошибка уходила в zone: тап по плитке молча не работал.
      p.log("DetailVM: pickImage failed: ${e.code}");
      if (context != null && context.mounted) {
        AppSnackBar.error(context,
            message: e.code.endsWith('access_denied')
                ? "Kameraga ruxsat berilmagan. Sozlamalardan ruxsat bering"
                : "Rasmni olib bölmadi. Qayta urinib köring");
      }
    } catch (e) {
      p.log("DetailVM: pickImage failed: $e");
      if (context != null && context.mounted) {
        AppSnackBar.error(context,
            message: "Rasmni olib bölmadi. Qayta urinib köring");
      }
    } finally {
      _isPickerActive = false;
      _pendingPickSlot = null;
    }
  }

  /// Ошибки загрузки справочников — отдельно от ошибок сохранения.
  String? fruitLoadError;
  String? varietyLoadError;

  static const _noReference =
      "Röyxat yuklanmadi. Internetni tekşirib, qayta urinib köring";

  Future<void> getFruit() async {
    isLoading = true;
    fruitLoadError = null;
    notifyListeners();
    try {
      final data = await _appRepositoryImpl.getFruits();
      if (data != null) fruitList = fruitModelFromJson(data);
    } catch (e) {
      l.e("getFruit: $e");
    } finally {
      if (fruitList.isEmpty) fruitLoadError = _noReference;
      isLoading = false;
      notifyListeners();
    }
    unawaited(_prefetchFruitDetails());
  }

  static DateTime? _detailsPrefetchedAt;

  /// Сорт обязателен, а без сети шторка берёт сорта/подвои только из
  /// кеша. Поэтому при сети раз в 12 ч кешируем справочники всех мев —
  /// по одной меве за раз, в фоне.
  Future<void> _prefetchFruitDetails() async {
    final last = _detailsPrefetchedAt;
    if (fruitList.isEmpty ||
        (last != null &&
            DateTime.now().difference(last) < const Duration(hours: 12))) {
      return;
    }
    // Метку ставим до await: повторный getFruit не запустит второй проход.
    _detailsPrefetchedAt = DateTime.now();
    if (!await NetworkUtils.hasInternetConnection()) {
      _detailsPrefetchedAt = last;
      return;
    }
    for (final fruit in List.of(fruitList)) {
      try {
        await Future.wait([
          _appRepositoryImpl.getFruitsVerity(verity: fruit.id.toString()),
          _appRepositoryImpl.getFruitsRootstocks(rootstocks: fruit.name),
        ]);
      } catch (e) {
        l.e("prefetchFruitDetails: $e");
      }
    }
  }

  /// Сорта и подвои выбранной мевы. Подвой необязателен — ошибка
  /// показывается только для сортов.
  Future<void> loadFruitDetails(FruitModel fruit) async {
    fruitVerityList = [];
    fruitRootList = [];
    isLoading2 = true;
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
      l.e("loadFruitDetails: $e");
    }
    // Пока грузилось, выбрали другую меву — ответ устарел (её загрузка
    // сама снимет спиннер). Меву сбросили — спиннер снимаем здесь.
    if (selectedFruit != fruit) {
      if (selectedFruit == null) {
        isLoading2 = false;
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
    isLoading2 = false;
    notifyListeners();
  }

  int? _selectedPlantationType;
  int? get selectedPlantationType => _selectedPlantationType;
  void setPlantationType(int? bogTuri) {
    _selectedPlantationType = bogTuri;
    _clearFieldError('plantation_type');
    _clearFieldError('type_choice');
    // Type-specific dropdowns (bog/uzum/issiqxona type + bog subtype) are
    // each shown only for their matching plantationType — switching away
    // must clear all of them, otherwise a stale selection from a
    // previous type stays in the payload invisibly.
    if (bogTuri != 1) {
      _selectedBogType = null;
      _selectedBogSubtype = null;
    }
    if (bogTuri != 2) {
      _selectedUzumType = null;
    }
    if (bogTuri != 3) {
      _selectedIssiqxonaType = null;
    }
    notifyListeners();
  }

  int? _selectedBogType;
  int? get selectedBogType => _selectedBogType;
  void setBogType(int? bogType) {
    _selectedBogType = bogType;
    _clearFieldError('type_choice');
    // Subtype-дропдаун виден в UI только при bogType == 1 (intensiv) —
    // переключение на любой другой bogType должно сбрасывать ранее
    // выбранный subtype, иначе он остаётся в payload невидимым для
    // юзера и сервер получает subtype для типа, у которого их не бывает
    // ("Для данного типа нет подтипов", 500).
    if (bogType != 1) {
      _selectedBogSubtype = null;
    }
    notifyListeners();
  }

  int? _selectedIssiqxonaType;
  int? get selectedIssiqxonaType => _selectedIssiqxonaType;
  void setIssiqxonaType(int? issiqxonaType) {
    _selectedIssiqxonaType = issiqxonaType;
    _clearFieldError('type_choice');
    notifyListeners();
  }

  int? _selectedUzumType;
  int? get selectedUzumType => _selectedUzumType;
  void setUzumType(int? uzumType) {
    _selectedUzumType = uzumType;
    _clearFieldError('type_choice');
    notifyListeners();
  }

  int? _selectedBogSubtype;
  int? get selectedBogSubtype => _selectedBogSubtype;
  void setBogSubtype(int? bogSubtype) {
    _selectedBogSubtype = bogSubtype;
    _clearFieldError('subtype');
    notifyListeners();
  }

  int? _selectedYerType;
  int? get selectedYerType => _selectedYerType;
  void setYerType(int? yerType) {
    _selectedYerType = yerType;
    _clearFieldError('land_type');
    notifyListeners();
  }

  int? _selectedSubsidyType;
  int? get selectedSubsidyType => _selectedSubsidyType;
  void setSubsidyType(int? subsidyType) {
    _selectedSubsidyType = subsidyType;
    _clearFieldError('sub_type');
    notifyListeners();
  }

  /// Полный сброс формы перед началом новой плантации. `detailVM` —
  /// autoDispose и в норме пересоздаётся между заходами на DetailPage, но
  /// autoDispose снимается только когда ПОСЛЕДНИЙ слушатель отписался —
  /// быстрая навигация (карта → detail → back → карта → detail для того
  /// же фермера) может застать ещё живой инстанс с данными предыдущей
  /// плантации. Без явного сброса они утекают во вторую плантацию того же
  /// фермера (selectedFruit/selectedDetails/switches/контроллеры не
  /// трогает setValue — тот выставляет только farmerId/coordinates).
  void resetForNewPlantation(WidgetRef ref) {
    notUsableArea.clear();
    emptyArea.clear();
    emptyAreaPolygon = null;
    notUsableAreaPolygon = null;
    dealNumberController.clear();
    resolutionNumberController.clear();
    dealFilePath = null;
    resolutionFilePath = null;
    dealDate = null;
    resolutionDate = null;
    konturInputController.clear();
    tomchiSystemsArea.clear();
    tomchiSystemsCount.clear();
    investmentMahhalliyAmount.clear();
    investmentXorijiyAmount.clear();
    subsidiyaContract.clear();
    subsidiyaAmount.clear();
    trellisTemirInstalledArea.clear();
    trellisTemirCount.clear();
    trellisBetonInstalledArea.clear();
    trellisBetonCount.clear();
    cultivatedArea.clear();
    sxema1.clear();
    sxema2.clear();
    economicInefficientAreaController.clear();
    tonnaController.clear();
    commentsController.clear();

    for (final c in reservoirsBetonliVolumes) {
      if (c != reservoirsBetonliVolume) c.dispose();
    }
    reservoirsBetonliVolumes
      ..clear()
      ..add(reservoirsBetonliVolume..clear());
    for (final c in reservoirsQoplamaliVolumes) {
      if (c != reservoirsQoplamaliVolume) c.dispose();
    }
    reservoirsQoplamaliVolumes
      ..clear()
      ..add(reservoirsQoplamaliVolume..clear());

    ref.read(switchTomchi.notifier).state = false;
    ref.read(switchFenced.notifier).state = false;
    ref.read(switchIsFertile.notifier).state = false;
    ref.read(switchSubsidiya.notifier).state = false;
    ref.read(switchEfficiency.notifier).state = false;
    ref.read(switchTrellis.notifier).state = false;
    ref.read(switchTrellisBeton.notifier).state = false;
    ref.read(switchTrellisTemir.notifier).state = false;
    ref.read(switchReservoir.notifier).state = false;
    ref.read(switchReservoirsBeton.notifier).state = false;
    ref.read(switchReservoirsQoplamali.notifier).state = false;
    ref.read(switchInvestmentXorjiy.notifier).state = false;
    ref.read(switchInvestmentMahhalliy.notifier).state = false;
    ref.read(switchIqtisodiy.notifier).state = false;

    unumdorlikValue = 50;
    _selectedDate = null;
    _selectedDate2 = null;
    _selectedDate3 = null;
    selectedFruit = null;
    selectedFruitVariety = null;
    selectedFruitRoot = null;
    selectedDetails = [];
    selectedSubsidy = [];
    konturNumbers = [];
    _imageFiles.clear();
    _hiddenSlotPhotos.clear();
    editingDetailIndex = null;
    _resetErrors();
    errorMessage = null;

    _selectedPlantationType = null;
    _selectedBogType = null;
    _selectedIssiqxonaType = null;
    _selectedUzumType = null;
    _selectedBogSubtype = null;
    _selectedYerType = null;
    _selectedSubsidyType = null;
    syncPhotoSlots(ref, shift: false);

    notifyListeners();
  }

  void setValue({
    required int id,
    required List<Coordinate> coordinate,
    Map<String, double>? userLocation,
    double? polygonArea,
    DateTime? collectedAt,
  }) {
    farmerId = id;
    coordinates = coordinate;
    this.userLocation = userLocation;
    this.polygonArea = polygonArea;
    _collectedAt = collectedAt;
  }

  /// Фото мев идут слотами 1..n после основного (см. getPhotoDescription):
  /// при вставке/удалении мевы сдвигаем фото, чтобы подписи не съезжали.
  void _shiftImages(int from, int delta) {
    final moved = {
      for (final e in _imageFiles.entries)
        if (e.key >= from) e.key + delta: e.value,
    };
    _imageFiles.removeWhere((k, _) => k >= from);
    _imageFiles.addAll(moved);
  }

  // Условные слоты фото после мев (порядок — как в getPhotoDescription):
  // какие сейчас показаны и фото скрытых слотов.
  final Map<String, bool> _photoSlotOn = {};
  final Map<String, File> _hiddenSlotPhotos = {};

  /// Вызывать после смены yer turi, ochiq maydon и свитчей tomchi/
  /// shpaller/suv havzasi: появился или исчез слот — сдвигаем фото после
  /// него, иначе снимок «Shpaller» подпишется как «Tomchilab sug'orish».
  /// Фото исчезнувшего слота откладываем и возвращаем вместе со слотом.
  /// [shift] = false — только запомнить состояние (черновик, сброс).
  void syncPhotoSlots(WidgetRef ref, {bool shift = true}) {
    final want = {
      'lalmi': selectedYerType == 1,
      'ochiq': (double.tryParse(_norm(emptyArea.text.trim())) ?? 0) > 0,
      'tomchi': ref.read(switchTomchi),
      'shpaller': ref.read(switchTrellis),
      'suv': ref.read(switchReservoir),
    };
    var slot = 1 + selectedDetails.length;
    for (final MapEntry(key: tag, value: on) in want.entries) {
      if (shift && on != (_photoSlotOn[tag] ?? false)) {
        if (on) {
          _shiftImages(slot, 1);
          final photo = _hiddenSlotPhotos.remove(tag);
          if (photo != null) _imageFiles[slot] = photo;
        } else {
          final photo = _imageFiles.remove(slot);
          if (photo != null) _hiddenSlotPhotos[tag] = photo;
          _shiftImages(slot + 1, -1);
        }
      }
      _photoSlotOn[tag] = on;
      if (on) slot++;
    }
    if (shift) notifyListeners();
  }

  void _insertDetail(int index, FruitArea fa) {
    _clearFieldError('fruit');
    _shiftImages(1 + index, 1);
    selectedDetails.insert(index, fa);
    notifyListeners();
  }

  /// Удаляет мевали майдон вместе с его фото; возвращает функцию отмены.
  VoidCallback? removeDetailAt(int index) {
    if (index < 0 || index >= selectedDetails.length) return null;
    final fa = selectedDetails.removeAt(index);
    final photo = _imageFiles.remove(1 + index);
    _shiftImages(2 + index, -1);
    notifyListeners();
    return () {
      _insertDetail(index, fa);
      if (photo != null) _imageFiles[1 + index] = photo;
      notifyListeners();
    };
  }

  /// Удаляет субсидию; возвращает функцию отмены.
  VoidCallback? removeSubsidy(int index) {
    if (index < 0 || index >= selectedSubsidy.length) return null;
    final item = selectedSubsidy.removeAt(index);
    notifyListeners();
    return () {
      selectedSubsidy.insert(index.clamp(0, selectedSubsidy.length), item);
      notifyListeners();
    };
  }

  /// Есть ли что терять при выходе с формы.
  bool hasChanges(WidgetRef ref) {
    final controllers = [
      notUsableArea,
      emptyArea,
      dealNumberController,
      resolutionNumberController,
      konturInputController,
      tomchiSystemsArea,
      tomchiSystemsCount,
      investmentMahhalliyAmount,
      investmentXorijiyAmount,
      trellisTemirInstalledArea,
      trellisTemirCount,
      trellisBetonInstalledArea,
      trellisBetonCount,
      commentsController,
      ...reservoirsBetonliVolumes,
      ...reservoirsQoplamaliVolumes,
    ];
    final switches = [
      switchTomchi,
      switchIsFertile,
      switchSubsidiya,
      switchTrellis,
      switchReservoir,
      switchInvestmentXorjiy,
      switchInvestmentMahhalliy,
    ];
    return controllers.any((c) => c.text.trim().isNotEmpty) ||
        switches.any((s) => ref.read(s)) ||
        _selectedDate != null ||
        unumdorlikValue != 50 ||
        _selectedPlantationType != null ||
        _selectedYerType != null ||
        dealDate != null ||
        resolutionDate != null ||
        dealFilePath != null ||
        resolutionFilePath != null ||
        konturNumbers.isNotEmpty ||
        selectedDetails.isNotEmpty ||
        selectedSubsidy.isNotEmpty ||
        _imageFiles.isNotEmpty;
  }

  void setFruitVariety(FruitVarietyModel? fruitVariety) {
    selectedFruitVariety = fruitVariety;
    _clearFieldError('sheet_variety');
    notifyListeners();
  }

  void setFruitRoot(FruitRootstocksModel? fruitRoot) {
    selectedFruitRoot = fruitRoot;
    notifyListeners();
  }

  void setFruit(FruitModel? fruit) {
    selectedFruit = fruit;
    _clearFieldError('sheet_fruit');
    notifyListeners();
  }

  void setSelectedDate(DateTime date) {
    _selectedDate = date;
    _clearFieldError('date');
    notifyListeners();
  }

  void setSelectedDate2(DateTime date) {
    _selectedDate2 = date;
    _clearFieldError('sheet_date');
    notifyListeners();
  }

  void clearSelectedDate2() {
    _selectedDate2 = null;
    notifyListeners();
  }

  void setSelectedDate3(DateTime date) {
    _selectedDate3 = date;
    _clearFieldError('sub_year');
    notifyListeners();
  }

  // Маску держит decimalFormatter поля: здесь только снять ошибку и
  // пересчитать итог площади (без правки text — курсор не прыгает).
  void setNotUsableArea(String _) {
    _clearFieldError('not_usable_area');
    notifyListeners();
  }

  /// «Oçiq maydon» > 0 добавляет слот фото — syncPhotoSlots уведомляет.
  void setEmptyArea(WidgetRef ref) {
    _clearFieldError('empty_area');
    syncPhotoSlots(ref);
  }

  /// [includePending] — прибавить меву, которая ещё заполняется в шторке
  /// (только для итога в самой шторке: смахнутая шторка оставляет поля).
  double getTotalArea(WidgetRef ref, {bool includePending = false}) {
    // empty_area
    final empty = double.tryParse(emptyArea.text.replaceAll(',', '.')) ?? 0.0;

    // not_usable_area
    final notUsable =
        double.tryParse(notUsableArea.text.replaceAll(',', '.')) ?? 0.0;

    // Правка в шторке: старые значения мевы заменяет то, что в полях.
    final details = [
      for (var i = 0; i < selectedDetails.length; i++)
        if (!includePending || i != editingDetailIndex) selectedDetails[i],
    ];

    // economic_inefficient_area (сумма всех экономически неэффективных площадей)
    double economicInefficient = 0.0;
    for (final fruitArea in details) {
      if (fruitArea.iqtisodiysamarasiz == true) {
        economicInefficient += fruitArea.economicInefficientArea ?? 0.0;
      }
    }

    // planted_area (сумма всех обычных площадей)
    double planted = 0.0;
    for (final fruitArea in details) {
      if (fruitArea.iqtisodiysamarasiz == false) {
        planted += fruitArea.area ?? 0.0;
      }
    }

    if (!includePending) {
      return empty + notUsable + economicInefficient + planted;
    }

    // Добавляем текущий фрукт, если он заполняется
    final isIqtisodiy = ref.read(switchIqtisodiy);
    if (isIqtisodiy) {
      economicInefficient += double.tryParse(
              economicInefficientAreaController.text.replaceAll(',', '.')) ??
          0.0;
    } else {
      planted +=
          double.tryParse(cultivatedArea.text.replaceAll(',', '.')) ?? 0.0;
    }

    return empty + notUsable + economicInefficient + planted;
  }

  void setUnumdorlikValue(double value) {
    unumdorlikValue = value.roundToDouble().clamp(1, 100);
    notifyListeners();
  }

  /// Поле площади в шторке мевы: снять ошибку, пересчитать итог.
  void onSheetAreaChanged(String field) {
    _clearFieldError(field);
    notifyListeners();
  }
}
