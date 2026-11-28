/// نگهداری مصرف روزانهٔ ترافیک (بایت) با منطق delta-safe.
///
/// شمارندهٔ هسته پس از هر reconnect از صفر شروع می‌شود؛ [apply] با تشخیص
/// baseline اولین نمونه، ریست شمارنده (delta منفی) و پرش‌های غیرمعتبر،
/// فقط افزایش واقعی همان روز را ثبت می‌کند.
class DailyUsageStore {
  final Map<String, int> byDay;
  int lastTotal;

  /// بیشینهٔ افزایش قابل قبول در یک نمونه (مقابل مقادیر خراب شمارنده).
  static const int maxJumpBytes = 64 << 20;

  DailyUsageStore(this.byDay, this.lastTotal);

  static String dayKey(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  /// یک نمونهٔ جدید از مجموع ترافیک را اعمال می‌کند؛ true = مصرف جدید ثبت شد.
  bool apply(int newTotal, String key) {
    if (lastTotal < 0) {
      lastTotal = newTotal; // baseline اولین نمونه بعد از اتصال
      return false;
    }
    final delta = newTotal - lastTotal;
    lastTotal = newTotal;
    if (delta <= 0) return false; // شمارنده ریست شده
    if (delta > maxJumpBytes) return false; // مقدار خراب
    byDay[key] = (byDay[key] ?? 0) + delta;
    return true;
  }

  /// حذف روزهای قدیمی‌تر از [keep] روز.
  void trim(DateTime now, {int keep = 21}) {
    if (byDay.length <= keep) return;
    final keys = byDay.keys.toList()..sort();
    for (final k in keys.take(byDay.length - keep)) {
      byDay.remove(k);
    }
  }
}
