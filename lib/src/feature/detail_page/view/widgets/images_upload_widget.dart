import 'dart:io';
import 'package:flutter/material.dart';
import 'form_style.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

class ImageUploadListWidget extends StatelessWidget {
  final Function(BuildContext, int)
      showImagePicker; // Обновлено: принимает context
  final Function(int) getImageFile;
  final Function(int)? removeImage; // Новый параметр для удаления
  final Function(int)? getPhotoDescription; // Описание для каждого фото
  final Future<void> Function(int, {BuildContext? context})?
      pickImageFromGallery; // Выбрать из галереи
  final Future<void> Function(int, {BuildContext? context})?
      pickImageFromCamera; // Сфотографировать
  final int itemCount; // Количество полей для отображения
  final bool isSpecialUser; // Флаг специального пользователя
  /// Незаполненный обязательный слот: красная рамка при ошибке.
  final int? errorSlot;

  const ImageUploadListWidget({
    super.key,
    required this.showImagePicker,
    required this.getImageFile,
    this.removeImage,
    this.getPhotoDescription,
    this.pickImageFromGallery,
    this.pickImageFromCamera,
    this.itemCount = 4, // По умолчанию 4 поля
    this.isSpecialUser = false, // По умолчанию false
    this.errorSlot,
  });

  static const double _tileWidth = 160;
  static const double _tileHeight = 120;

  void _showOptions(BuildContext context, int index) {
    showModalBottomSheet(
      showDragHandle: true,
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Kameradan oliş'),
              onTap: () {
                Navigator.pop(sheetContext);
                if (pickImageFromCamera != null) {
                  pickImageFromCamera!(index, context: context);
                } else {
                  showImagePicker(context, index);
                }
              },
            ),
            // Галерея — только для специальных пользователей
            if (isSpecialUser)
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galereyadan tanlaş'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (pickImageFromGallery != null) {
                    pickImageFromGallery!(index, context: context);
                  } else {
                    showImagePicker(context, index);
                  }
                },
              ),
            ListTile(
              leading:
                  Icon(Icons.delete_outline, color: context.colors.destructive),
              title: Text("Öçiriş",
                  style: TextStyle(color: context.colors.destructive)),
              onTap: () async {
                Navigator.pop(sheetContext);
                final ok = await confirmFormAction(
                  context,
                  title: "Rasmni öçiriş",
                  message: "Bu rasmni öçirmoqçimisiz?",
                  confirmLabel: "Öçiriş",
                );
                if (ok) removeImage!(index);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Row в горизонтальном скролле: высота — по содержимому, подписи
    // при крупном шрифте не обрезаются.
    return bleedToFormSectionEdges(SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(left: formSectionInset),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int index = 0; index < itemCount; index++)
            Builder(builder: (context) {
              final File? uploadedImage = getImageFile(index);
              final hasImage = uploadedImage != null;
              final String photoDescription = getPhotoDescription != null
                  ? getPhotoDescription!(index)
                  : 'Rasm ${index + 1}';
              final radius = BorderRadius.circular(AppRadii.md);
              // Одно действие и для InkWell, и для Semantics: excludeSemantics
              // отбрасывает tap потомков, без него TalkBack не нажмёт плитку.
              void onTap() => hasImage && removeImage != null
                  ? _showOptions(context, index)
                  : showImagePicker(context, index);

              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SizedBox(
                  width: _tileWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: hasImage
                            ? "$photoDescription: rasm yuklangan, özgartiriş"
                            : "$photoDescription: rasm yuklaş",
                        excludeSemantics: true,
                        onTap: onTap,
                        child: Material(
                          color: formFieldFill(context),
                          shape: RoundedRectangleBorder(
                            borderRadius: radius,
                            side: index == errorSlot && !hasImage
                                ? BorderSide(color: c.error, width: 1.5)
                                : BorderSide.none,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onTap,
                            child: SizedBox(
                              width: _tileWidth,
                              height: _tileHeight,
                              child: uploadedImage != null
                                  // Декод под размер плитки, а не 1920 px.
                                  // Ширина с запасом под cover: 16:9 и 4:3
                                  // покрывают высоту плитки без апскейла.
                                  ? Image.file(
                                      uploadedImage,
                                      fit: BoxFit.cover,
                                      cacheWidth: (_tileHeight *
                                              16 /
                                              9 *
                                              MediaQuery.devicePixelRatioOf(
                                                  context))
                                          .round(),
                                      // Файл могли удалить до показа.
                                      errorBuilder: (context, error, stack) =>
                                          Icon(
                                        Icons.broken_image_outlined,
                                        color: c.iconSecondary,
                                      ),
                                    )
                                  : Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add_a_photo_outlined,
                                          color: c.iconSecondary,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Rasm ${index + 1}',
                                          style: AppTypography.caption(context)
                                              .copyWith(color: c.textTertiary),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                      // Подпись под фото
                      const SizedBox(height: 4),
                      ExcludeSemantics(
                        child: Text(
                          photoDescription,
                          textAlign: TextAlign.center,
                          style: AppTypography.labelSmall(context)
                              .copyWith(color: c.textTertiary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    ));
  }
}
