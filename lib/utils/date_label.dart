String _two(int value) => value.toString().padLeft(2, '0');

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

/// 12월 20일 오후 9:04
String momentLabel(DateTime? time, {DateTime? now}) =>
    time == null ? '' : '${dayLabel(time, now: now)} ${clockLabel(time)}';

/// 목록 오른쪽에 두는 짧은 시각. 오늘이면 오후 9:04, 아니면 12월 20일.
String recentLabel(DateTime? time, {DateTime? now}) =>
    isSameDay(time, now ?? DateTime.now())
        ? clockLabel(time)
        : dayLabel(time, now: now);

bool isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return a == b;
  final x = a.toLocal();
  final y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}
