import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter/material.dart';
import 'package:mobile/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Вход пользователя и отображение списков', (tester) async {
    await tester.pumpWidget(const FamilyListApp());
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);

    expect(fields, findsNWidgets(2));

    await tester.enterText(fields.at(0), 'user1');
    await tester.enterText(fields.at(1), '123456');

    await tester.tap(find.byType(ElevatedButton));

 await tester.pump(const Duration(seconds: 5));
await tester.pumpAndSettle();

    expect(find.text('Мои покупки'), findsOneWidget);
  });
}