import 'dart:io';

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
  group('новые фото до «Saqlaş» только на телефоне', () {
    late EditVM vm;
    final a = File('a.jpg'), b = File('b.jpg');
    setUp(() {
      vm = EditVM();
      final d = _detail([10, 11]);
      vm.applyImages(EditPlantationModel.fromJson(d), d);
    });

    test('добавленное фото — в слоте после серверных, не отправлено', () {
      vm.addLocalPhoto(a);
      expect(vm.existingImages, ["https://x/10.jpg", "https://x/11.jpg"]);
      expect(vm.getImageFile(1), isNull);
      expect(vm.getImageFile(2), a);
      expect(vm.hasUnsavedPhotos, isTrue);
    });

    test('замена серверного: старое помечено, новое в конце', () {
      vm.addLocalPhoto(a, replaceIndex: 0);
      expect(vm.imageIds, [11]);
      expect(vm.getImageFile(1), a);
      expect(vm.hasUnsavedPhotos, isTrue);
    });

    test('замена и удаление ещё не отправленного — только локально', () {
      vm.addLocalPhoto(a);
      vm.addLocalPhoto(b, replaceIndex: 2);
      expect(vm.getImageFile(2), b);
      expect(vm.getImageFile(3), isNull);
      expect(vm.removeExistingImage(2), isTrue);
      expect(vm.getImageFile(2), isNull);
      expect(vm.imageIds, [10, 11]);
      expect(vm.hasUnsavedPhotos, isFalse);
    });
  });

  group('отправка фото по «Saqlaş»', () {
    late List<String> log;
    late Set<String> failing; // пути, загрузка которых падает (раз за разом)
    late int limitFailures; // сколько первых загрузок падает «по лимиту»

    Future<PhotoSyncResult> sync(
            {List<int> deletes = const [],
            List<(String, int?)> uploads = const [],
            int? limit,
            int serverCount = 0}) =>
        EditVM.syncPhotos(
          deletes: deletes,
          uploads: uploads,
          limit: limit,
          serverCount: serverCount,
          upload: (path) async {
            log.add('up $path');
            if (limitFailures > 0) {
              limitFailures--;
              return false;
            }
            return !failing.contains(path);
          },
          delete: (id) async {
            log.add('del $id');
            return true;
          },
        );

    setUp(() {
      log = [];
      failing = {};
      limitFailures = 0;
    });

    test('простые удаления — первыми, замена удаляет старое после загрузки',
        () async {
      final r = await sync(deletes: [5], uploads: [('a', 10), ('b', null)]);
      expect(log, ['del 5', 'up a', 'del 10', 'up b']);
      expect(r.failedUploads + r.lost + r.failedDeletes, 0);
    });

    test('у лимита: старое удаляется, новое загружается со второй попытки',
        () async {
      limitFailures = 1;
      final r = await sync(uploads: [('a', 10)]);
      expect(log, ['up a', 'del 10', 'up a']);
      expect(r.lost, 0);
      expect(r.failedUploads, 0);
    });

    test('замена не загрузилась и со второго раза — потеря, так и говорим',
        () async {
      failing = {'a'};
      final r = await sync(uploads: [('a', 10)]);
      expect(log, ['up a', 'del 10', 'up a']);
      expect(r.lost, 1);
    });

    test('у лимита замена сразу удаляет старое — без неудачной попытки',
        () async {
      final r = await sync(uploads: [('a', 10)], limit: 10, serverCount: 10);
      expect(log, ['del 10', 'up a']);
      expect(r.lost + r.failedUploads, 0);
    });

    test('ниже лимита замена по-прежнему бережная: сначала загрузка', () async {
      await sync(uploads: [('a', 10)], limit: 10, serverCount: 5);
      expect(log, ['up a', 'del 10']);
    });

    test('простые удаления освобождают место для замены', () async {
      await sync(
          deletes: [5], uploads: [('a', 10)], limit: 10, serverCount: 10);
      expect(log, ['del 5', 'up a', 'del 10']);
    });

    test('новое без замены не загрузилось — ничего не удаляем', () async {
      failing = {'b'};
      final r = await sync(uploads: [('b', null)]);
      expect(log, ['up b']);
      expect(r.failedUploads, 1);
    });
  });

  test('заменили фото, потом удалили замену — прежнее тоже удаляется', () {
    final vm = EditVM();
    final d = _detail([10, 11]);
    vm.applyImages(EditPlantationModel.fromJson(d), d);
    vm.addLocalPhoto(File('a.jpg'), replaceIndex: 0);
    expect(vm.imageIds, [11]);
    vm.removeExistingImage(1); // замена — первая после серверных
    expect(vm.getImageFile(1), isNull);
    expect(vm.imageIds, [11]);
    expect(vm.hasUnsavedPhotos, isTrue); // 10 ждёт удаления
  });

  group('лимит фото из карточки', () {
    Map<String, dynamic> detail(int n, int? limit) => {
          ..._detail([for (var i = 0; i < n; i++) 10 + i]),
          if (limit != null) "images_limit": limit,
        };

    test('на лимите новое фото добавить нельзя, замену — можно', () {
      final vm = EditVM();
      final d = detail(10, 10);
      vm.applyImages(EditPlantationModel.fromJson(d), d);
      expect(vm.imagesLimit, 10);
      expect(vm.canAddPhoto, isFalse);
      vm.removeExistingImage(0);
      expect(vm.canAddPhoto, isTrue);
      vm.addLocalPhoto(File('a.jpg'));
      expect(vm.canAddPhoto, isFalse);
    });

    test('замена не считается лишним фото', () {
      final vm = EditVM();
      final d = detail(10, 10);
      vm.applyImages(EditPlantationModel.fromJson(d), d);
      vm.addLocalPhoto(File('a.jpg'), replaceIndex: 0);
      expect(vm.canAddPhoto, isFalse);
    });

    test('бэк не прислал лимит — не ограничиваем', () {
      final vm = EditVM();
      final d = detail(12, null);
      vm.applyImages(EditPlantationModel.fromJson(d), d);
      expect(vm.canAddPhoto, isTrue);
    });
  });
}
