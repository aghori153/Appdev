import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Groups digits the South Asian way as the user types: 5200000 shows as
/// 52,00,000, so a missing or extra zero is easy to spot.
class RupeeInputFormatter extends TextInputFormatter {
  static final _format = NumberFormat.decimalPattern('en_IN');

  /// The largest amount that can be typed (99 crore), so `int.parse`
  /// never overflows on a stuck key.
  static const maxDigits = 10;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > maxDigits) return oldValue;
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.isEmpty) return const TextEditingValue();

    final text = _format.format(int.parse(digits));
    // Keep the cursor after the same number of digits it was after, so
    // typing in the middle doesn't jump to the end.
    final digitsBeforeCursor = newValue.text
        .substring(0, newValue.selection.end.clamp(0, newValue.text.length))
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var offset = 0;
    var seen = 0;
    while (offset < text.length && seen < digitsBeforeCursor) {
      if (RegExp(r'\d').hasMatch(text[offset])) seen++;
      offset++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  /// "52,00,000" -> 5200000; null when empty.
  static int? parse(String text) {
    final digits = text.replaceAll(RegExp(r'\D'), '');
    return digits.isEmpty ? null : int.parse(digits);
  }

  static String format(int rupees) => _format.format(rupees);
}
