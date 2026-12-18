import 'package:agro_employee_public/design_system/components/controls.dart'
    show AppStatus;
import 'package:agro_employee_public/localization/app_strings.dart';

/// Статус плантации по флагам модерации — один на все экраны (карточка
/// списка, детали, карты, «Yaqin atrofda», плантации фермера).
/// Приоритет: запрос на удаление > отказ > одобрено > на модерации.
/// Запрос на удаление красится как отказ.
(String, AppStatus) plantationStatus({
  bool isDeleting = false,
  bool isRejected = false,
  bool isChecked = false,
}) {
  if (isDeleting) return (AppStrings.deletionRequested, AppStatus.rejected);
  if (isRejected) return (AppStrings.rejected, AppStatus.rejected);
  if (isChecked) return (AppStrings.approved, AppStatus.approved);
  return (AppStrings.pending, AppStatus.pending);
}
