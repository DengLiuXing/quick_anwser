String _twoDigits(int value) => value.toString().padLeft(2, '0');

String formatClock(DateTime time) => '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';

String formatSessionTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(time.year, time.month, time.day);
  final diff = today.difference(day).inDays;
  final clock = formatClock(time);
  if (diff == 0) return '今天 $clock';
  if (diff == 1) return '昨天 $clock';
  if (time.year == current.year) return '${time.month}月${time.day}日 $clock';
  return '${time.year}年${time.month}月${time.day}日 $clock';
}
