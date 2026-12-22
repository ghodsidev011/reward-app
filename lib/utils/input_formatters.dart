import 'package:flutter/services.dart';

import 'format.dart';

/// ورودی فقط رقم لاتین می‌پذیرد؛ ارقام فارسی/عربی را هم به لاتین تبدیل می‌کند.
class DigitsInputFormatter extends TextInputFormatter {
  const DigitsInputFormatter({this.maxLength});

  final int? maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = digitsOnly(newValue.text);
    if (maxLength != null && digits.length > maxLength!) {
      digits = digits.substring(0, maxLength);
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
