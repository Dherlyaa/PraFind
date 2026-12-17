import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pradita_find_mobile/main.dart';

void main() {
  testWidgets('PraditaFindApp menampilkan halaman login awal', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PraditaFindApp());

    expect(find.text('PraFind'), findsOneWidget);
    expect(find.text('Masuk ke PraFind'), findsOneWidget);
    expect(find.byKey(const Key('email_input')), findsOneWidget);
    expect(find.byKey(const Key('password_input')), findsOneWidget);
  });
}
