import 'package:flutter_test/flutter_test.dart';
import 'package:apk_jajang/main.dart';

void main() {
  testWidgets('ApkJajangApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ApkJajangApp());
    expect(find.byType(ApkJajangApp), findsOneWidget);
  });
}