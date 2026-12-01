import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/src/feature/detail_page/view/widgets/images_upload_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // excludeSemantics у плитки отбрасывал tap InkWell: TalkBack не мог
  // добавить обязательное фото.
  testWidgets('плитка фото нажимается из TalkBack', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      child: MaterialApp(
        theme: ThemeData(extensions: const [AdaptiveColors.light]),
        home: Scaffold(
          body: ImageUploadListWidget(
            showImagePicker: (_, __) => taps++,
            getImageFile: (_) => null,
            itemCount: 1,
          ),
        ),
      ),
    ));
    final tile = find.bySemanticsLabel(RegExp('rasm yuklaş'));
    expect(tester.getSemantics(tile).getSemanticsData()
        .hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel(RegExp('rasm yuklaş')));
    expect(taps, 1);
    handle.dispose();
  });
}
