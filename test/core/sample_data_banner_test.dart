import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/config/env.dart';
import 'package:katalog_siparis/core/widgets/sample_data_banner.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester,
          {required bool visible, VoidCallback? onTap}) =>
      tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: SampleDataBanner(
          visible: visible,
          child: Align(
            alignment: Alignment.topRight,
            child: IconButton(
                onPressed: onTap ?? () {}, icon: const Icon(Icons.person)),
          ),
        ),
      ));

  testWidgets('Sahte modda etiket görünür, altındaki düğmeye basılabilir',
      (tester) async {
    var taps = 0;
    await pump(tester, visible: true, onTap: () => taps++);

    expect(tester.widget<Banner>(find.byType(Banner)).message, 'ÖRNEK VERİ');
    await tester.tap(find.byType(IconButton));
    expect(taps, 1);
  });

  testWidgets('Gerçek API ile etiket yok', (tester) async {
    await pump(tester, visible: false);

    expect(find.byType(Banner), findsNothing);
  });

  test('Varsayılan gerçek API; sahte mod yalnızca açıkça istenince', () {
    expect(Env.useFakeApi, const bool.fromEnvironment('USE_FAKE_API'));
  });
}
