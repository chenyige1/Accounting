import 'package:intl/intl.dart';

final moneyFormatter = NumberFormat('#,##0.00', 'zh_CN');
final timeFormatter = DateFormat('HH:mm');

String formatMoney(int cents) => '¥ ${moneyFormatter.format(cents / 100)}';
String formatSignedMoney(int cents, {required bool positive}) =>
    '${positive ? '+' : '-'}${moneyFormatter.format(cents.abs() / 100)}';
String formatDate(DateTime date) => '${date.month}月${date.day}日';
String formatTime(DateTime date) => timeFormatter.format(date);
String twoDigits(int value) => value.toString().padLeft(2, '0');

int? parseCents(String input, {bool signed = false}) {
  final value = input.trim();
  if (!(signed
          ? RegExp(r'^-?[0-9]{1,10}(\.[0-9]{0,2})?$')
          : RegExp(r'^[0-9]{1,10}(\.[0-9]{0,2})?$'))
      .hasMatch(value))
    return null;
  final parts = value.replaceFirst('-', '').split('.');
  final fraction = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
  final cents = int.parse(parts[0]) * 100 + int.parse(fraction);
  return value.startsWith('-') ? -cents : cents;
}

String inputAmount(int cents) =>
    '${cents < 0 ? '-' : ''}${cents.abs() ~/ 100}.${twoDigits(cents.abs() % 100)}';
