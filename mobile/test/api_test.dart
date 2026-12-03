import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  test('API формирует правильные заголовки авторизации', () {
    final result = Api.headers('test-token');

    expect(result['Content-Type'], 'application/json');
    expect(result['Authorization'], 'Bearer test-token');
  });

  test('Правильно рассчитывается количество страниц', () {
    expect(calculateTotalPages(0, 10), 1);
    expect(calculateTotalPages(5, 10), 1);
    expect(calculateTotalPages(10, 10), 1);
    expect(calculateTotalPages(11, 10), 2);
    expect(calculateTotalPages(25, 10), 3);
  });
}