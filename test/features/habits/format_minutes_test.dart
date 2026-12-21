import 'package:flutter_test/flutter_test.dart';

import 'package:momentum/features/habits/domain/format_minutes.dart';

void main() {
  group('formatMinutes', () {
    test('menos de una hora: solo minutos', () {
      expect(formatMinutes(0), '0m');
      expect(formatMinutes(1), '1m');
      expect(formatMinutes(45), '45m');
      expect(formatMinutes(59), '59m');
    });

    test('horas exactas: solo horas', () {
      expect(formatMinutes(60), '1h');
      expect(formatMinutes(120), '2h');
      expect(formatMinutes(600), '10h');
    });

    test('horas y minutos', () {
      expect(formatMinutes(61), '1h 1m');
      expect(formatMinutes(75), '1h 15m');
      expect(formatMinutes(165), '2h 45m');
    });

    test('negativos cuentan como 0', () {
      expect(formatMinutes(-5), '0m');
    });
  });
}
