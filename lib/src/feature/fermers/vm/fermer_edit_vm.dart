import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/utils/dio_error_utils.dart';
import '../../../core/utils/network_utils.dart';
import '../../../core/utils/sanitization_utils.dart';
import '../../../data/model/farmer/farmer_list_model.dart';
import '../../../data/repository/app_repository_impl.dart';
import 'farmer_form_vm.dart';

/// Редактирование существующего фермера. ИНН — read-only (никогда не
/// отправляется на изменение); правила остальных полей общие с
/// созданием ([FarmerFormVm]).
class FermerEditVm extends ChangeNotifier with FarmerFormVm {
  final int farmerId;

  FermerEditVm({required this.farmerId}) {
    _init();
  }

  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  bool isLoadingInitial = true;
  String? loadError;

  bool isUpdating = false;
  String? errorMessage;

  @override
  bool get validatesInn => false;

  /// Значения полей сразу после загрузки — для [isDirty].
  List<String> _initial = const [];

  List<TextEditingController> get _editable =>
      [name, founderName, directorName, phoneNumber, address, establishedYear];

  /// Есть несохранённые правки — при выходе спросить подтверждение.
  bool get isDirty {
    if (_initial.isEmpty) return false;
    final now = _editable;
    for (var i = 0; i < now.length; i++) {
      if (now[i].text != _initial[i]) return true;
    }
    return false;
  }

  /// Повтор загрузки после ошибки.
  void retryLoad() {
    isLoadingInitial = true;
    loadError = null;
    notifyListeners();
    _init();
  }

  Future<void> _init() async {
    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final farmerData = await _appRepositoryImpl.getFarmerById(farmerId);
      if (disposed) return;
      if (farmerData == null) {
        // Без сети это не «не найден» — берём причину из репозитория.
        loadError = AppRepositoryImpl.lastErrorMessage ??
            "Fermer maʼlumotlari topilmadi";
        isLoadingInitial = false;
        notifyListeners();
        return;
      }

      final model = FarmerModel.fromJson(jsonDecode(farmerData));
      name.text = model.name ?? '';
      founderName.text = model.founderName ?? '';
      directorName.text = model.directorName ?? '';
      address.text = model.address ?? '';
      establishedYear.text = model.establishedYear?.toString() ?? '';
      inn.text = model.inn?.toString() ?? '';
      // Бэк хранит номер и с кодом страны, и без — приводим к маске поля,
      // иначе первое касание переформатирует текст и форма «грязная».
      phoneNumber.text = FarmerValidators.phoneText(model.phoneNumber);
      _initial = [for (final c in _editable) c.text];

      // Слушатели — только после заполнения, иначе простановка .text
      // мигнёт ошибками на загрузке.
      attachValidation();

      isLoadingInitial = false;
      notifyListeners();
    } catch (e) {
      if (disposed) return;
      loadError = DioErrorUtils.messageFromAny(e);
      isLoadingInitial = false;
      notifyListeners();
    }
  }

  String _sanitizeInput(String input) => SanitizationUtils.sanitizeInput(input);

  /// Пере-запрашивает orginfo.uz по уже известному (read-only) ИНН.
  Future<void> refetchOrgInfo() => lookupOrgInfo();

  Future<bool> saveChanges() async {
    isUpdating = true;
    errorMessage = null;
    notifyListeners();

    try {
      // Свежий фетч прямо перед сохранением — не переиспользуем данные с
      // открытия страницы, чтобы не перетереть чужие правки, сделанные
      // пока эта страница была открыта.
      AppRepositoryImpl.lastErrorMessage = null;
      final farmerData = await _appRepositoryImpl.getFarmerById(farmerId);
      if (disposed) return false;
      if (farmerData == null) {
        errorMessage = AppRepositoryImpl.lastErrorMessage ??
            "Fermer maʼlumotlari topilmadi";
        return false;
      }

      final model = FarmerModel.fromJson(jsonDecode(farmerData));
      final updateData = model.toJson();

      updateData["name"] = _sanitizeInput(name.text);
      updateData["founder_name"] = _sanitizeInput(founderName.text);
      updateData["director_name"] = _sanitizeInput(directorName.text);
      updateData["phone_number"] =
          NetworkUtils.stripCountryCode(phoneNumber.text);
      updateData["address"] = _sanitizeInput(address.text);
      updateData["established_year"] = int.parse(establishedYear.text.trim());
      // inn/district/id/email/created_by остаются как пришли со свежего фетча

      final response = await _appRepositoryImpl.updateFarmer(
        id: farmerId,
        data: updateData,
      );
      if (disposed) return false;

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
      errorMessage = serverError(response);
      return false;
    } catch (e) {
      errorMessage = DioErrorUtils.messageFromAny(e);
      return false;
    } finally {
      isUpdating = false;
      notifyListeners();
    }
  }
}
