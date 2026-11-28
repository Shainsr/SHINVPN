// قالب‌بندی مقادیر قابل نمایش برای رابط کاربری.

String fmtBytes(num bytes, {bool isSpeed = false}) {
  final suffix = isSpeed ? '/s' : '';
  if (bytes <= 1023) return '${bytes.toInt()} B$suffix';
  if (bytes <= 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB$suffix';
  }
  if (bytes <= 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB$suffix';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB$suffix';
}

String fmtSpeed(int bps) {
  if (bps < 1024) return '$bps B/s';
  if (bps < 1024 * 1024) return '${(bps / 1024).toStringAsFixed(1)} KB/s';
  return '${(bps / (1024 * 1024)).toStringAsFixed(2)} MB/s';
}

String fmtAgo(int ms) {
  if (ms <= 0) return 'هرگز';
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes <= 0) return 'همین الان';
  if (d.inMinutes <= 59) return '${d.inMinutes} دقیقه پیش';
  if (d.inHours <= 23) return '${d.inHours} ساعت پیش';
  return '${d.inDays} روز پیش';
}

String fmtDurationClock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// متن هشدار انقضای اشتراک — فقط برای ۳ روز آخر یا منقضی (برای بج قرمز).
String expiryBadge(int expireSec, DateTime now) {
  if (expireSec <= 0) return '';
  final days =
      DateTime.fromMillisecondsSinceEpoch(expireSec * 1000)
          .difference(now)
          .inDays;
  if (days < 0) return 'منقضی شده';
  if (days == 0) return 'امروز منقضی می‌شود';
  if (days <= 3) return 'انقضا در $days روز';
  return '';
}

/// نام روز هفته به فارسی (دوشنبه=۰ … یکشنبه=۶).
const List<String> kWeekdayNamesFa = [
  'دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنجشنبه', 'جمعه', 'شنبه', 'یکشنبه',
];

String weekdayNameFa(DateTime t) => kWeekdayNamesFa[t.weekday - 1];

/// مقایسهٔ نسخه‌های سه‌قسمتی (۱٫۲٫۱۰ > ۱٫۲٫۹). true یعنی remote جدیدتر است.
bool isNewerVersion(String remote, String local) {
  List<int> parts(String v) => v
      .replaceAll(RegExp(r'[^0-9.]'), '')
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();
  final a = parts(remote);
  final b = parts(local);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}
