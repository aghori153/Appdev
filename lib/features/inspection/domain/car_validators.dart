/// Form checks for the inspection request. Each returns an error message,
/// or null when the value is fine (the shape `TextFormField.validator`
/// expects).
abstract final class CarValidators {
  static const firstYear = 1980;

  static String? required(String? value, String what) =>
      (value?.trim() ?? '').isEmpty ? 'Enter the $what' : null;

  static String? year(String? value, {DateTime? now}) {
    final year = int.tryParse(value?.trim() ?? '');
    final latest = (now ?? DateTime.now()).year + 1;
    if (year == null) return 'Enter the year';
    if (year < firstYear || year > latest) {
      return 'Enter a year between $firstYear and $latest';
    }
    return null;
  }

  static String? mileage(String? value) {
    final km = parseNumber(value);
    if (km == null) return 'Enter the mileage';
    if (km > 1000000) return 'That mileage looks too high';
    return null;
  }

  static String? price(String? value) {
    final rupees = parseNumber(value);
    if (rupees == null) return 'Enter your asking price';
    if (rupees < 100000) return 'Enter the full price in rupees';
    return null;
  }

  /// Pakistani mobile number: 03XXXXXXXXX or +923XXXXXXXXX, spaces and
  /// dashes allowed.
  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (digits.isEmpty) return 'Enter a phone number';
    if (!RegExp(r'^(03\d{9}|\+923\d{9})$').hasMatch(digits)) {
      return 'Enter a mobile number like 0300 1234567';
    }
    return null;
  }

  /// "1,250,000" or "12 50 000" -> 1250000. Null if it isn't a number.
  static int? parseNumber(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[,\s]'), '');
    if (digits.isEmpty) return null;
    final n = int.tryParse(digits);
    return n == null || n < 0 ? null : n;
  }
}
