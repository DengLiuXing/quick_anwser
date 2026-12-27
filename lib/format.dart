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

final RegExp _leadingSkipNotice = RegExp(
  r'^[ \t]*>[ \t]*已跳过[^\r\n]*(?:\r?\n|$)',
);

/// 去掉模型答案开头约定输出的 `> 已跳过：...` 引用行，仅用于列表预览。
String stripLeadingSkipNotice(String markdown) {
  final text = markdown.trimLeft();
  final match = _leadingSkipNotice.firstMatch(text);
  if (match == null) return text;
  return text.substring(match.end).trimLeft();
}

/// 列表预览用文本：省略开头的跳过说明；若没有剩余正文则回退显示原文。
String previewAnswerText(String answer) {
  final trimmed = answer.trim();
  final stripped = stripLeadingSkipNotice(trimmed).trim();
  return stripped.isEmpty ? trimmed : stripped;
}
