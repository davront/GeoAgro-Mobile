import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/fruit_area_sheet_form.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/fruit_catalog_form.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/sub_area_form.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo implements AppRepositoryImpl {
  @override
  Future<String?> getFruits() async =>
      '[{"id":1,"name":"Olma"},{"id":2,"name":"Şaftoli"}]';

  @override
  Future<String?> getFruitsVerity({required String verity}) async => verity ==
          '2'
      ? '[{"id":20,"name":"Inçir","fruit":2},{"id":21,"name":"Redhaven","fruit":2}]'
      : '[{"id":10,"name":"Golden","fruit":1}]';

  @override
  Future<String?> getFruitsRootstocks({required String rootstocks}) async =>
      '[{"id":30,"name":"M9","fruit":1}]';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _iq = StateProvider<bool>((ref) => false);
final _fenced = StateProvider<bool>((ref) => false);

class _Host extends ChangeNotifier
    with SubAreaForm, FruitCatalogForm, FruitAreaSheetForm<FruitArea> {
  final errors = <String, String>{};
  var detailsErrorCleared = 0;

  @override
  final AppRepositoryImpl fruitRepository = _FakeRepo();
  @override
  List<FruitModel> fruitList = [];
  @override
  void setFruitListLoading(bool value) {}
  @override
  void setFruitDetailsLoading(bool value) {}
  @override
  void logFruitError(String where, Object error) {}

  @override
  List<Coordinate> get subAreaContour => const [];
  @override
  double? get subAreaContourHa => null;
  @override
  TextEditingController subAreaController(SubAreaKind kind) => cultivatedArea;
  @override
  String subAreaField(SubAreaKind kind) => 'sheet_area';
  @override
  String get subAreaZonesField => 'fruit';
  @override
  String subAreaFail(String field, String message) => errors[field] = message;
  @override
  void subAreaClearError(String field) => errors.remove(field);

  @override
  StateProvider<bool> get sheetIqtisodiySwitch => _iq;
  @override
  StateProvider<bool> get sheetFencedSwitch => _fenced;
  @override
  void clearSheetErrors() =>
      errors.removeWhere((k, _) => k.startsWith('sheet_'));
  @override
  void clearDetailsError() => detailsErrorCleared++;
  @override
  FruitArea fruitAreaFromSheet(WidgetRef ref, bool iqtisodiy) => FruitArea(
        fruit: selectedFruit?.id,
        variety: selectedFruitVariety?.id,
        area: double.tryParse(cultivatedArea.text.replaceAll(',', '.')),
        iqtisodiysamarasiz: iqtisodiy,
      );
}

Future<WidgetRef> _ref(WidgetTester tester) async {
  late WidgetRef ref;
  await tester.pumpWidget(ProviderScope(
    child: Consumer(builder: (_, r, __) {
      ref = r;
      return const SizedBox();
    }),
  ));
  return ref;
}

void main() {
  testWidgets('prefill: справочник грузится, мева/сорт/подвой — по id',
      (tester) async {
    final ref = await _ref(tester);
    final host = _Host()
      ..selectedDetails = [
        FruitArea(
          fruit: 1,
          variety: 10,
          rootstock: 30,
          // Имя устарело — id важнее.
          fruitName: 'Şaftoli',
          plantedYear: '2019',
          area: 1.5,
          schema: '4X2.5',
          fenced: true,
          iqtisodiysamarasiz: false,
        ),
      ];

    await host.prefillDetail(0, ref);

    expect(host.fruitList, hasLength(2));
    expect(host.editingDetailIndex, 0);
    expect(host.selectedFruit?.id, 1);
    expect(host.selectedFruitVariety?.id, 10);
    expect(host.selectedFruitRoot?.id, 30);
    expect(host.selectedDate2, DateTime(2019));
    expect(host.cultivatedArea.text, '1,5');
    expect(host.tonnaController.text, '');
    expect((host.sxema1.text, host.sxema2.text), ('4', '2,5'));
    expect(ref.read(_fenced), isTrue);
    expect(ref.read(_iq), isFalse);
  });

  testWidgets('prefill: без id — по имени в любом алфавите', (tester) async {
    final ref = await _ref(tester);
    final host = _Host()
      ..selectedDetails = [
        FruitArea(
          fruitName: 'Shaftoli',
          varietyName: 'Inchir',
          economicInefficientArea: 0.4,
          iqtisodiysamarasiz: true,
        ),
      ];

    await host.prefillDetail(0, ref);

    expect(host.selectedFruit?.id, 2);
    expect(host.selectedFruitVariety?.id, 20);
    expect(host.selectedFruitRoot, isNull);
    expect(host.economicInefficientAreaController.text, '0,4');
    expect(ref.read(_iq), isTrue);
    expect(ref.read(_fenced), isFalse);
  });

  testWidgets('reset снимает все ошибки шторки и индекс правки',
      (tester) async {
    final ref = await _ref(tester);
    final host = _Host()
      ..editingDetailIndex = 0
      ..errors.addAll({
        'sheet_area': 'a',
        'sheet_fruit': 'b',
        'sheet_date': 'c',
        'fruit': 'd',
      });
    host.cultivatedArea.text = '1';
    ref.read(_iq.notifier).state = true;

    host.resetFields(ref);

    expect(host.errors.keys, ['fruit']);
    expect(host.editingDetailIndex, isNull);
    expect(host.cultivatedArea.text, isEmpty);
    expect(ref.read(_iq), isFalse);
  });

  test('put: новая — в конец, правка — на место', () {
    final host = _Host()
      ..selectedDetails = [FruitArea(area: 1), FruitArea(area: 2)];

    host.putDetail(FruitArea(area: 3));
    expect(host.selectedDetails.map((d) => d.area), [1, 2, 3]);

    host.editingDetailIndex = 0;
    host.putDetail(FruitArea(area: 9));
    expect(host.selectedDetails.map((d) => d.area), [9, 2, 3]);
    expect(host.detailsErrorCleared, 2);
  });

  testWidgets('addSelectedDetail кладёт правку на место и чистит шторку',
      (tester) async {
    final ref = await _ref(tester);
    final host = _Host()
      ..selectedDetails = [FruitArea(fruit: 1, variety: 10, area: 1)];
    await host.prefillDetail(0, ref);
    host.setSelectedDate2(DateTime(2020));
    host.cultivatedArea.text = '2,5';
    host.sxema1.text = '4';
    host.sxema2.text = '2';

    host.addSelectedDetail(ref);

    expect(host.selectedDetails.single.area, 2.5);
    expect(host.editingDetailIndex, isNull);
    expect(host.selectedFruit, isNull);
  });
}
