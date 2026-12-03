
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('Отображается страница входа FamilyList', (WidgetTester tester) async {
    await tester.pumpWidget(const FamilyListApp());

    expect(find.text('FamilyList'), findsOneWidget);
    expect(find.text('Семейный список покупок'), findsOneWidget);
    expect(find.text('Логин'), findsOneWidget);
    expect(find.text('Пароль'), findsOneWidget);
    expect(find.text('Войти'), findsOneWidget);
  });
}
