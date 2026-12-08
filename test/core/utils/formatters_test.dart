import 'package:bidcar/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Formatters.pkr', () {
    test('uses South Asian digit grouping', () {
      expect(Formatters.pkr(4250000), 'Rs 42,50,000');
      expect(Formatters.pkr(12500000), 'Rs 1,25,00,000');
    });

    test('formats small amounts without grouping noise', () {
      expect(Formatters.pkr(0), 'Rs 0');
      expect(Formatters.pkr(950), 'Rs 950');
      expect(Formatters.pkr(85000), 'Rs 85,000');
    });
  });

  group('Formatters.pkrShort', () {
    test('uses lakh from one lakh up to one crore', () {
      expect(Formatters.pkrShort(100000), 'Rs 1 lakh');
      expect(Formatters.pkrShort(4250000), 'Rs 42.5 lakh');
      expect(Formatters.pkrShort(9999000), 'Rs 99.99 lakh');
    });

    test('uses crore from one crore up', () {
      expect(Formatters.pkrShort(10000000), 'Rs 1 crore');
      expect(Formatters.pkrShort(12500000), 'Rs 1.25 crore');
      expect(Formatters.pkrShort(200000000), 'Rs 20 crore');
    });

    test('falls back to the full form under one lakh', () {
      expect(Formatters.pkrShort(99999), 'Rs 99,999');
    });
  });

  test('Formatters.km groups mileage', () {
    expect(Formatters.km(48200), '48,200 km');
  });

  test('Formatters.date uses day, short month and year', () {
    expect(Formatters.date(DateTime(2026, 12, 9)), '9 Dec 2026');
  });
}
