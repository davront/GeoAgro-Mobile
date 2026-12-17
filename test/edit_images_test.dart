import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _detail(List<int> ids) => {
      "id": 1,
      "images": [
        for (final id in ids) {"id": id, "image_url": "https://x/$id.jpg"}
      ],
    };

void main() {
  test('удалённое фото не возвращается после загрузки нового', () {
    final vm = EditVM();
    final before = _detail([10, 11]);
    vm.applyImages(EditPlantationModel.fromJson(before), before);

    expect(vm.removeExistingImage(0), isTrue);
    expect(vm.existingImages, ["https://x/11.jpg"]);

    // Новое фото загружено сразу, старое на сервере до сохранения.
    final after = _detail([10, 11, 12]);
    vm.applyImages(EditPlantationModel.fromJson(after), after);

    expect(vm.existingImages, ["https://x/11.jpg", "https://x/12.jpg"]);
    expect(vm.imageIds, [11, 12]);
  });
}
