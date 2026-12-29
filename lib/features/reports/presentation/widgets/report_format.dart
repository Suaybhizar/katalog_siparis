import 'package:intl/intl.dart';

const _weekdays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// "23.12.2026" (saatsiz gün).
String formatDay(DateTime day) =>
    '${_two(day.day)}.${_two(day.month)}.${day.year}';

/// "23.12.2026 Çar".
String formatDayWithWeekday(DateTime day) =>
    '${formatDay(day)} ${_weekdays[day.weekday - 1]}';

/// Eksen etiketi: "23.12".
String formatDayShort(DateTime day) => '${_two(day.day)}.${_two(day.month)}';

/// "Aralık 2026".
String formatMonth(DateTime month) =>
    '${_months[month.month - 1]} ${month.year}';

/// Eksen etiketi: "Ara 26".
String formatMonthShort(DateTime month) =>
    '${_months[month.month - 1].substring(0, 3)} ${_two(month.year % 100)}';

final _count = NumberFormat.decimalPattern('tr_TR');

/// Adet ve sipariş sayısı: "12.500".
String formatCount(int value) => _count.format(value);
