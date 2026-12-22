String _two(int value) => value.toString().padLeft(2, '0');

/// 2026-12-20 21:04
String dateTimeLabel(DateTime? time) {
  if (time == null) return '';
  final local = time.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

/// 12월 20일. 올해가 아니면 연도를 붙인다.
String dayLabel(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final local = time.toLocal();
  final day = '${local.month}월 ${local.day}일';
  final thisYear = (now ?? DateTime.now()).toLocal().year;
  return local.year == thisYear ? day : '${local.year}년 $day';
}

/// 오후 9:04
String clockLabel(DateTime? time) {
  if (time == null) return '';
  final local = time.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  return '${local.hour < 12 ? '오전' : '오후'} $hour:${_two(local.minute)}';
}

bool isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return a == b;
  final x = a.toLocal();
  final y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}
