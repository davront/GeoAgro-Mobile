import 'package:agro_employee_public/src/feature/detail_page/vm/reservoir_form.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Host extends ChangeNotifier with ReservoirForm {
  @override
  final TextEditingController reservoirsBetonliVolume = TextEditingController();
  @override
  final TextEditingController reservoirsQoplamaliVolume =
      TextEditingController();
}

void main() {
  test('удаление основного резервуара переносит текст следующего в основной',
      () {
    final host = _Host()..initializeReservoirs();
    host.addBetonReservoir();
    host.reservoirsBetonliVolumes[1].text = '5';

    host.removeBetonReservoir(0);

    expect(host.reservoirsBetonliVolumes, hasLength(1));
    expect(host.reservoirsBetonliVolumes.first, same(host.reservoirsBetonliVolume));
    expect(host.reservoirsBetonliVolume.text, '5');
  });

  test('последний резервуар не удаляется, дополнительный удаляется по индексу',
      () {
    final host = _Host()..initializeReservoirs();
    host.removeBetonReservoir(0);
    expect(host.reservoirsBetonliVolumes, hasLength(1));

    host.addQoplamaliReservoir();
    host.removeQoplamaliReservoir(1);
    expect(host.reservoirsQoplamaliVolumes, hasLength(1));
    expect(host.reservoirsQoplamaliVolumes.first, same(host.reservoirsQoplamaliVolume));
  });

  test('сброс оставляет по одному пустому основному полю каждого вида', () {
    final host = _Host()..initializeReservoirs();
    host.addBetonReservoir();
    host.addQoplamaliReservoir();
    host.reservoirsBetonliVolume.text = '3';
    host.reservoirsQoplamaliVolumes[0].text = '4';

    host.resetReservoirs();

    expect(host.reservoirsBetonliVolumes, [host.reservoirsBetonliVolume]);
    expect(host.reservoirsQoplamaliVolumes, [host.reservoirsQoplamaliVolume]);
    expect(host.reservoirsBetonliVolume.text, isEmpty);
    expect(host.reservoirsQoplamaliVolume.text, isEmpty);
  });
}
