import 'package:flutter_test/flutter_test.dart';
import 'package:shin_vpn/core/constants.dart';
import 'package:shin_vpn/core/formatters.dart';
import 'package:shin_vpn/core/usage.dart';

void main() {
  group('DailyUsageStore', () {
    test('first sample is a baseline (nothing recorded)', () {
      final s = DailyUsageStore({}, -1);
      expect(s.apply(1000, '2026-11-28'), isFalse);
      expect(s.byDay, isEmpty);
    });

    test('accumulates positive deltas', () {
      final s = DailyUsageStore({}, -1);
      s.apply(1000, '2026-11-28');
      expect(s.apply(3000, '2026-11-28'), isTrue);
      expect(s.apply(4000, '2026-11-28'), isTrue);
      expect(s.byDay['2026-11-28'], 3000);
    });

    test('counter reset after reconnect (negative delta) re-baselines', () {
      final s = DailyUsageStore({}, -1);
      s.apply(10000, '2026-11-28');
      // reconnect → شمارنده از صفر
      expect(s.apply(500, '2026-11-28'), isFalse);
      expect(s.byDay['2026-11-28'], isNull);
      expect(s.apply(2000, '2026-11-28'), isTrue);
      expect(s.byDay['2026-11-28'], 1500);
    });

    test('absurd jumps are ignored', () {
      final s = DailyUsageStore({}, -1);
      s.apply(1000, '2026-11-28');
      final huge = 1000 + DailyUsageStore.maxJumpBytes + 1;
      expect(s.apply(huge, '2026-11-28'), isFalse);
      expect(s.byDay, isEmpty);
    });

    test('usage can span days', () {
      final s = DailyUsageStore({}, -1);
      s.apply(100, 'd1');
      s.apply(300, 'd1');
      s.apply(700, 'd2');
      expect(s.byDay['d1'], 200);
      expect(s.byDay['d2'], 400);
    });

    test('trim keeps only the newest days', () {
      final s = DailyUsageStore({
        'd1': 1, 'd2': 2, 'd3': 3, 'd4': 4, 'd5': 5,
      }, -1);
      s.trim(DateTime.now(), keep: 3);
      expect(s.byDay.keys.toSet(), {'d3', 'd4', 'd5'});
    });

    test('dayKey format', () {
      expect(DailyUsageStore.dayKey(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('expiryBadge', () {
    final now = DateTime(2026, 11, 28);
    int sec(int days) =>
        DateTime(2026, 11, 28)
                .add(Duration(days: days))
                .millisecondsSinceEpoch ~/
            1000;

    test('empty for far expiry', () {
      expect(expiryBadge(sec(30), now), isEmpty);
    });

    test('urgent text within 3 days', () {
      expect(expiryBadge(sec(2), now), 'انقضا در 2 روز');
    });

    test('today means expires today', () {
      expect(expiryBadge(sec(0), now), 'امروز منقضی می‌شود');
    });

    test('past is expired', () {
      expect(expiryBadge(sec(-1), now), 'منقضی شده');
    });

    test('zero expire means unlimited', () {
      expect(expiryBadge(0, now), isEmpty);
    });
  });

  test('accent palette has 5 distinct colors', () {
    final colors = kAccentChoices.map((e) => e.$2).toSet();
    expect(kAccentChoices.length, 5);
    expect(colors.length, 5);
  });
}
