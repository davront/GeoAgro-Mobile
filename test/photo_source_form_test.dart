import 'package:agro_employee_public/src/feature/detail_page/vm/photo_source_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

class _Host with PhotoSourceForm {}

void main() {
  testWidgets('обычному пользователю — сразу камера, без шторки',
      (tester) async {
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }),
    ));

    final host = _Host();
    expect(host.isSpecialUser, isFalse);

    final source = await host.chooseImageSource(context,
        cameraLabel: 'Kamera', galleryLabel: 'Galereya');
    await tester.pump();

    expect(source, ImageSource.camera);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Galereya'), findsNothing);
  });
}
