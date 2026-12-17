import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import '../../../../../localization/app_strings.dart';
import '../widget/edit_dialogs.dart';

class EditImageUploadListWidget extends StatelessWidget {
  final Future<void> Function(BuildContext context, int cardId,
      {int? replaceIndex}) showImagePicker;
  final File? Function(int) getImageFile;
  final List<String>? existingImages;

  /// Помечает фото на удаление; false — удалить нельзя.
  final bool Function(int)? removeExistingImage;
  final bool Function(int)? isUploadingAt;
  final int itemCount; // Количество полей для отображения

  const EditImageUploadListWidget({
    super.key,
    required this.showImagePicker,
    required this.getImageFile,
    this.existingImages,
    this.removeExistingImage,
    this.isUploadingAt,
    this.itemCount = 4, // По умолчанию 4 поля
  });

  /// [local] — фото ещё не отправлено: удаляется сразу, без вопроса.
  Future<void> _onExistingTap(BuildContext context, int index,
      {bool local = false}) async {
    final action = await showModalBottomSheet<String>(
      showDragHandle: true,
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text("Boşqa rasmga almaştiriş"),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              ListTile(
                leading: Icon(Icons.delete_outline,
                    color: context.colors.destructive),
                title: Text(AppStrings.buttonDelete,
                    style: TextStyle(color: context.colors.destructive)),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ),
        );
      },
    );
    if (!context.mounted) return;
    if (action == 'edit') {
      await showImagePicker(context, index, replaceIndex: index);
    } else if (action == 'delete') {
      if (local) {
        removeExistingImage!(index);
        return;
      }
      final ok = await confirmEditAction(
        context,
        title: "Rasmni öçirasizmi?",
        message: "Rasm saqlaş tugmasi bosilganda serverdan öçiriladi.",
      );
      if (!ok || !context.mounted) return;
      if (removeExistingImage!(index)) {
        AppSnackBar.info(context,
            message: "Rasm saqlaş tugmasi bosilganda öçiriladi");
      } else {
        AppSnackBar.error(context, message: "Bu rasmni öçirib bölmadi");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Используем переданное количество слотов
    final totalSlots = itemCount;

    return bleedToFormSectionEdges(SizedBox(
      height: 122,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(left: formSectionInset),
        itemCount: totalSlots,
        itemBuilder: (context, index) {
          File? uploadedImage = getImageFile(index);
          String? networkImage =
              (existingImages != null && existingImages!.length > index)
                  ? existingImages![index]
                  : null;
          final uploading = isUploadingAt?.call(index) == true;

          // Отправляется — действия нет: не кнопка, без ripple (TalkBack не
          // обещает нажатие).
          final VoidCallback? onTap = uploading
              ? null
              : uploadedImage != null || networkImage != null
                  ? (removeExistingImage == null
                      ? null
                      : () => _onExistingTap(context, index,
                          local: uploadedImage != null))
                  : () => showImagePicker(context, index);

          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Semantics(
              label: uploadedImage != null || networkImage != null
                  ? "Rasm ${index + 1}${uploadedImage != null ? ', saqlanmagan' : ''}"
                  : "Rasm ${index + 1}, böş",
              child: _SlotTap(
                onTap: onTap,
                child: Container(
                  width: 160,
                  height: 120,
                  decoration: BoxDecoration(
                    color: formFieldFill(context),
                    borderRadius: BorderRadius.circular(AppRadii.md),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Base content (original styles)
                      if (uploadedImage != null)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadii.md),
                            child: Image.file(
                              uploadedImage,
                              semanticLabel: "Yuklangan rasm",
                              fit: BoxFit.cover,
                              // Файл из кеша ОС могли удалить до показа.
                              errorBuilder: (context, error, stack) => Icon(
                                Icons.broken_image_outlined,
                                color: context.colors.textSecondary,
                                size: 40,
                              ),
                            ),
                          ),
                        )
                      else if (networkImage != null)
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadii.md),
                            child: CachedNetworkImage(
                              imageUrl: networkImage,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: formFieldFill(context),
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: formFieldFill(context),
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: context.colors.textSecondary,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                color: context.colors.textSecondary,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                "Rasm ${index + 1}",
                                style: AppTypography.caption(context).copyWith(
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Ещё не на сервере: уйдёт по «Saqlaş».
                      if (uploadedImage != null && !uploading)
                        Positioned(
                          left: AppSpacing.sm,
                          bottom: AppSpacing.sm,
                          child: AppStatusChip(
                            label: "Saqlanmagan",
                            status: AppStatus.pending,
                          ),
                        ),
                      // Loader overlay
                      if (uploading)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black45,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ));
  }
}

class _SlotTap extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  const _SlotTap({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return MaterialButton(
      onPressed: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      padding: EdgeInsets.zero,
      child: child,
    );
  }
}
