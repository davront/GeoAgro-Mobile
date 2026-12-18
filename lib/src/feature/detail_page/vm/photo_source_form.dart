import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/storage/app_storage.dart';

/// Источник фото в формах создания и правки: обычным пользователям сразу
/// камера, специальным — выбор «камера/галерея» в шторке.
mixin PhotoSourceForm {
  bool _isSpecialUser = false;

  /// Флаг специального пользователя (галерея доступна).
  bool get isSpecialUser => _isSpecialUser;

  /// Загрузить информацию о пользователе (isSpecialUser) из storage.
  Future<void> loadUserInfo() async {
    _isSpecialUser =
        await AppStorage.$readBool(key: StorageKey.isSpecialUser) ?? false;
  }

  /// Источник для выбора фото; null — пользователь ничего не выбрал в шторке.
  /// Подписи шторки передаёт экран: в create и edit они разные.
  Future<ImageSource?> chooseImageSource(BuildContext context,
      {required String cameraLabel, required String galleryLabel}) async {
    if (!_isSpecialUser) return ImageSource.camera;
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: Text(cameraLabel),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(galleryLabel),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );
  }
}
