import 'package:flutter/material.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../core/utils/network_utils.dart';
import '../../../core/utils/sanitization_utils.dart';
import '../../../data/repository/app_repository_impl.dart';

import '../../../data/model/farmer/create_fermer_model.dart';
import 'farmer_form_vm.dart';

class FermerCreateVm extends ChangeNotifier with FarmerFormVm {
  String? errorMessage;

  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  bool isLoading = false;

  @override
  bool get validatesInn => true;

  FermerCreateVm() {
    // Поле телефона начинается с префикса маски.
    phoneNumber.text = '+998';
    attachValidation();
  }

  /// Что-то введено — при выходе спросить подтверждение.
  bool get isDirty =>
      [name, founderName, directorName, address, inn, establishedYear]
          .any((c) => c.text.trim().isNotEmpty) ||
      phoneNumber.text.trim() != '+998';

  void _setLoading(bool value) {
    isLoading = value;
    notifyListeners();
  }

  String _sanitizeInput(String input) => SanitizationUtils.sanitizeInput(input);

  // Поиск организации по ИНН через orginfo.uz (автозаполнение названия и адреса)
  Future<void> fetchOrgInfoByInn() async {
    // Ошибку INN показываем, даже если поле ещё не трогали.
    touch(inn, force: true);
    if (innError == null) await lookupOrgInfo();
  }

  Future<bool> createFermer() async {
    _setLoading(true);
    try {
      // Глобальный districtId по умолчанию 0: без района из входа или
      // профиля фермер молча ушёл бы в чужой район.
      final district = await AppStorage.$readInt(key: StorageKey.districtId);
      if (disposed) return false;
      if (district == null || district <= 0) {
        errorMessage = "Hudud maʼlumoti topilmadi, qayta kiring";
        return false;
      }

      final fermerModel = CreateFermerModel(
        name: _sanitizeInput(name.text),
        founderName: _sanitizeInput(founderName.text),
        directorName: _sanitizeInput(directorName.text),
        phoneNumber: NetworkUtils.stripCountryCode(phoneNumber.text),
        address: _sanitizeInput(address.text),
        inn: inn.text.trim(),
        establishedYear: int.parse(establishedYear.text.trim()),
        district: "$district",
      );

      final response =
          await _appRepositoryImpl.postNewFermer(fermer: fermerModel);
      if (disposed) return false;
      if (response.statusCode == 200 || response.statusCode == 201) {
        errorMessage = null;
        return true;
      }
      errorMessage = serverError(response,
          innTaken: "Bu INN bilan fermer allaqaçon mavjud");
      return false;
    } catch (e) {
      errorMessage = DioErrorUtils.messageFromAny(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }
}
