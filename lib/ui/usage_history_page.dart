import 'package:flutter/material.dart';

import '../controller/instance.dart';
import '../core/formatters.dart';
import '../core/usage.dart';
import '../ui/theme.dart';

/// نمودار مصرف ۷ روز اخیر (دانلود + آپلود، ثبت‌شده روی همین دستگاه).
class UsageHistoryPage extends StatelessWidget {
  const UsageHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مصرف داده')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final now = DateTime.now();
          final days = <(DateTime, int)>[];
          for (var i = 6; i >= 0; i--) {
            final d = DateTime(now.year, now.month, now.day - i);
            final key = DailyUsageStore.dayKey(d);
            days.add((d, controller.usage.byDay[key] ?? 0));
          }
          final maxVal = days
              .map((e) => e.$2)
              .fold<int>(1, (a, b) => a > b ? a : b);
          final total7 =
              days.map((e) => e.$2).fold<int>(0, (a, b) => a + b);
          final accent = Theme.of(context).colorScheme.primary;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                fmtBytes(days.last.$2),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                              const Text('مصرف امروز',
                                  style: TextStyle(
                                      fontSize: 11, color: kMutedText)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              fmtBytes(total7),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                            const Text('مجموع ۷ روز',
                                style: TextStyle(
                                    fontSize: 11, color: kMutedText)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 140,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (d, v) in days)
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      v > 0
                                          ? fmtBytes(v,
                                              isSpeed: false)
                                          : '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 8,
                                          color: kMutedText),
                                    ),
                                    const SizedBox(height: 4),
                                    FractionallySizedBox(
                                      heightFactor:
                                          (v / maxVal).clamp(0.02, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: accent.withValues(
                                              alpha: v > 0 ? 0.75 : 0.15),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      weekdayNameFa(d),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: d.day == now.day
                                            ? accent
                                            : kMutedText,
                                        fontWeight: d.day == now.day
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'مصرف ترافیک از لحظه‌ی اتصال‌ها روی همین دستگاه ثبت می‌شود و شامل ترافیک مستقیم (بای‌پس) نیست.',
                  style: TextStyle(
                      fontSize: 11, color: kMutedText, height: 1.7),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
