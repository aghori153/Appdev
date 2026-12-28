import 'package:intl/intl.dart';

/// Formatting for prices and dates, kept in one place so every screen shows
/// them the same way.
abstract final class Formatters {
  // South Asian grouping: 42,50,000 rather than 4,250,000.
  static final _grouped = NumberFormat.decimalPattern('en_IN');
  static final _date = DateFormat('d MMM yyyy');
  static final _dateTime = DateFormat('d MMM, h:mm a');

  static const _lakh = 100000;
  static const _crore = 10000000;

  /// Full price: `Rs 42,50,000`.
  static String pkr(int rupees) => 'Rs ${_grouped.format(rupees)}';

  /// Short price for cards and chips: `Rs 42.5 lakh`, `Rs 1.25 crore`.
  /// Amounts under one lakh use the full form.
  static String pkrShort(int rupees) {
    if (rupees >= _crore) return 'Rs ${_trim(rupees / _crore)} crore';
    if (rupees >= _lakh) return 'Rs ${_trim(rupees / _lakh)} lakh';
    return pkr(rupees);
  }

  /// Mileage: `48,200 km`.
  static String km(int kilometres) => '${_grouped.format(kilometres)} km';

  /// Date: `9 Dec 2026`.
  static String date(DateTime value) => _date.format(value);

  /// "28 Dec, 5:40 PM": for offers, where the time matters.
  static String dateTime(DateTime value) => _dateTime.format(value);

  /// Up to two decimals, without trailing zeros: 42.50 -> 42.5, 1.00 -> 1.
  static String _trim(double value) {
    final fixed = value.toStringAsFixed(2);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}
