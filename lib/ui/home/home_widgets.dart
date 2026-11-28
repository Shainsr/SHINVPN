import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_v2ray_client/flutter_v2ray.dart';

import '../../controller/app_controller.dart';
import '../../controller/instance.dart';
import '../../core/constants.dart';
import '../../core/countries.dart';
import '../../core/formatters.dart';
import '../../models/server_item.dart';
import '../../models/subscription_item.dart';
import '../theme.dart';
import 'home_sheets.dart';

// ---------------------------------------------------------------------------
// مدل ردیف‌های لیست صفحهٔ اصلی (همه در یک ListView.builder lazy می‌شوند)
// ---------------------------------------------------------------------------

sealed class HomeRow {
  const HomeRow();
}

class TopAreaRow extends HomeRow {
  const TopAreaRow();
}

class UpdateBannerRow extends HomeRow {
  const UpdateBannerRow();
}

class NoServersRow extends HomeRow {
  const NoServersRow();
}

class FilterRow extends HomeRow {
  const FilterRow();
}

class GroupHeaderRow extends HomeRow {
  final String id;
  final String title;
  final SubscriptionItem? sub;
  final int count;
  final bool collapsed;
  final bool sorted;
  final bool byCountry;
  final bool testing;

  const GroupHeaderRow({
    required this.id,
    required this.title,
    required this.sub,
    required this.count,
    required this.collapsed,
    required this.sorted,
    required this.byCountry,
    required this.testing,
  });
}

class UsageRow extends HomeRow {
  final SubscriptionItem sub;
  const UsageRow(this.sub);
}

class CountryHeaderRow extends HomeRow {
  final String code;
  final int count;
  const CountryHeaderRow({required this.code, required this.count});
}

class ServerRow extends HomeRow {
  final ServerItem server;
  final bool last;
  const ServerRow(this.server, {required this.last});
}

// ---------------------------------------------------------------------------
// رنگ‌های صفحهٔ اصلی — از تم و accent انتخابی کاربر گرفته می‌شوند
// ---------------------------------------------------------------------------

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

bool _isAmoled() => controller.themeMode == AppThemeModeSetting.amoled;

Color _cardSurface(BuildContext context) =>
    homeCardSurface(context, amoled: _isAmoled());

Color _cardBorder(BuildContext context) => homeCardBorder(context);

// ---------------------------------------------------------------------------
// هدر بالای صفحه (افزودن / پیام‌ها / تنظیمات / اپراتورها)
// ---------------------------------------------------------------------------

class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final iconColor =
        _isDark(context) ? Colors.white : const Color(0xFF1E293B);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            icon: Icon(Icons.add_rounded, size: 30, color: iconColor),
            tooltip: 'افزودن سرور یا اشتراک',
            onPressed: () => showAddChooser(context),
          ),
          const Spacer(),
          // تنظیمات — نقطه‌ی قرمز یعنی پیام/بروزرسانی جدید در صندوق پیام‌ها
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: Icon(Icons.settings_rounded,
                      size: 28, color: iconColor),
                  tooltip: 'تنظیمات',
                  onPressed: () => openSettings(context),
                ),
                if (controller.hasUnreadMessages ||
                    controller.availableVersion.isNotEmpty)
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: kAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ناحیهٔ بالا: دکمهٔ پاور، وضعیت، کارت سرور متصل، آمار زنده
// ---------------------------------------------------------------------------

class TopArea extends StatelessWidget {
  const TopArea({super.key});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pending = c.pendingTarget;
    final connected = pending == null ? c.isConnected : false;
    final connecting = pending != null ||
        c.isConnecting ||
        c.engine.state.value == 'DISCONNECTING';
    final statusTitle = pending == false
        ? 'در حال قطع...'
        : connected
            ? 'متصل'
            : connecting
                ? 'در حال اتصال...'
                : 'آماده اتصال';

    return Column(
      children: [
        const SizedBox(height: 6),
        Center(
          child: PowerButton(
            connected: connected,
            connecting: connecting,
            onTap: () => controller.toggleVpn(),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            statusTitle,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        // چیپ اتصال هوشمند — فقط وقتی آمادهٔ اتصال است
        if (!connected && !connecting && c.servers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ActionChip(
              avatar: c.isFindingFastest
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bolt_rounded,
                      size: 17, color: kAccent),
              label: Text(
                c.isFindingFastest ? 'در حال تست سریع…' : 'اتصال هوشمند',
                style: const TextStyle(fontSize: 12),
              ),
              onPressed:
                  c.isFindingFastest ? null : () => c.smartConnect(),
            ),
          ),
        if (c.hasSleepTimer)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ActionChip(
                avatar: const Icon(Icons.bedtime_rounded,
                    size: 16, color: kAccent),
                label: Text(
                  'قطع خودکار تا ${fmtDurationClock(c.sleepRemaining)}',
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: () => showSleepTimerSheet(context),
              ),
            ),
          ),
        if (connected && c.selectedServer != null) ...[
          const SizedBox(height: 14),
          ConnectedServerCard(server: c.selectedServer!),
        ],
        if (connected) ...[
          const SizedBox(height: 12),
          const LiveStatsCard(),
        ],
        // دکمهٔ Hide everything
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => controller.updateSetting(
              () => controller.hideServerList = !controller.hideServerList,
            ),
            child: Text(
              c.hideServerList ? 'نمایش سرورها' : 'مخفی کردن همه',
              style: TextStyle(
                fontSize: 12.5,
                color: _isDark(context) ? Colors.white70 : Colors.black54,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class PowerButton extends StatelessWidget {
  final bool connected;
  final bool connecting;
  final VoidCallback onTap;

  const PowerButton({
    super.key,
    required this.connected,
    required this.connecting,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark(context);
    final primary = Theme.of(context).colorScheme.primary;
    final outerCircle = isDark
        ? Color.alphaBlend(primary.withValues(alpha: 0.25), const Color(0xFF161B27))
        : const Color(0xFFE5E7EB);
    final innerCircle = isDark
        ? Color.alphaBlend(primary.withValues(alpha: 0.25), const Color(0xFF161B27))
        : Colors.white;
    final powerIconColor = connected
        ? primary
        : (isDark ? const Color(0xFF111827) : const Color(0xFF3730A3));
    final ringColor = primary;

    return GestureDetector(
      onTap: onTap,
      onLongPress: () => showQuickActionsSheet(context),
      child: SizedBox(
        width: 210,
        height: 210,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 204,
              height: 204,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ringColor.withValues(
                    alpha: connected ? 1.0 : 0.55),
              ),
              child: Padding(
                padding: const EdgeInsets.all(2.2),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? const Color(0xFF111827)
                        : const Color(0xFFF4F5F8),
                  ),
                ),
              ),
            ),
            if (connecting)
              const SizedBox(
                width: 204,
                height: 204,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: kAccent,
                ),
              ),
            Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: outerCircle,
                boxShadow: [
                  BoxShadow(
                    color: ringColor.withValues(
                        alpha: isDark ? 0.35 : 0.15),
                    blurRadius: 28,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Center(
                child: Container(
                  width: 126,
                  height: 126,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: innerCircle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.power_settings_new_rounded,
                      size: 56,
                      color: powerIconColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ConnectedServerCard extends StatelessWidget {
  final ServerItem server;
  const ConnectedServerCard({super.key, required this.server});

  @override
  Widget build(BuildContext context) {
    final ping = server.pingFor(PingMode.real);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardSurface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAccent, width: 1.5),
      ),
      child: Row(
        children: [
          Text(flagOf(server.countryCode), style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  server.remark,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                const Text(
                  'سرور فعال',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (ping != null && ping > 0)
            Text(
              '$ping ms',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

class LiveStatsCard extends StatelessWidget {
  const LiveStatsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<V2RayStatus>(
      valueListenable: controller.engine.status,
      builder: (context, st, _) {
        return Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _cardSurface(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _cardBorder(context)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.timer_outlined,
                          size: 15, color: kAccent),
                      const SizedBox(width: 6),
                      Text(
                        st.duration,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () => controller.checkRealIp(),
                    child: ListenableBuilder(
                      listenable: controller,
                      builder: (context, _) {
                        if (controller.isCheckingIp) {
                          return const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 1.5),
                          );
                        }
                        if (controller.currentIp.isNotEmpty) {
                          return Text(
                            '${flagOf(controller.currentIpCountry)} ${controller.currentIp}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600),
                          );
                        }
                        return const Text(
                          'تست IP',
                          style: TextStyle(fontSize: 11, color: kMutedText),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // کیفیت زنده + تست سرعت
              Row(
                children: [
                  QualityDot(ms: controller.livePingMs),
                  const SizedBox(width: 6),
                  Text(
                    controller.livePingMs == null
                        ? 'کیفیت: —'
                        : (controller.livePingMs! < 0
                            ? 'کیفیت: قطع'
                            : '${controller.livePingMs} ms'),
                    style: const TextStyle(
                        fontSize: 11, color: kMutedText),
                  ),
                  const Spacer(),
                  const _SpeedTestChip(),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 34,
                width: double.infinity,
                child: CustomPaint(
                  painter: SpeedGraphPainter(
                    dl: controller.dlHistory,
                    ul: controller.ulHistory,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SpeedItem(
                      icon: Icons.arrow_downward_rounded,
                      color: kAccent,
                      speedText: fmtSpeed(st.downloadSpeed),
                      totalText: fmtBytes(st.download),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 28,
                    color: _cardBorder(context),
                  ),
                  Expanded(
                    child: SpeedItem(
                      icon: Icons.arrow_upward_rounded,
                      color: const Color(0xFF10B981),
                      speedText: fmtSpeed(st.uploadSpeed),
                      totalText: fmtBytes(st.upload),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// نقطه‌ی رنگی کیفیت اتصال زنده: سبز/زرد/قرمز/خاکستری.
class QualityDot extends StatelessWidget {
  final int? ms;
  const QualityDot({super.key, required this.ms});

  @override
  Widget build(BuildContext context) {
    Color color = kMutedText;
    final v = ms;
    if (v != null) {
      if (v < 0) {
        color = kBadRed;
      } else if (v <= 150) {
        color = kSuccessGreen;
      } else if (v <= 400) {
        color = kWarnAmber;
      } else {
        color = kBadRed;
      }
    }
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// دکمه/نتیجهٔ تست سرعت داخل کارت آمار.
class _SpeedTestChip extends StatelessWidget {
  const _SpeedTestChip();

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final accent = Theme.of(context).colorScheme.primary;
    if (c.speedTesting) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              value: c.speedTestProgress == 0.0 ? null : c.speedTestProgress,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            c.speedTestProgress == 0.0
                ? 'در حال تست…'
                : '${((c.speedTestProgress ?? 0) * 100).toStringAsFixed(0)}%',
            style: const TextStyle(fontSize: 11, color: kMutedText),
          ),
        ],
      );
    }
    return InkWell(
      onTap: () => c.runSpeedTest(),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.speed_rounded, size: 14, color: accent),
            const SizedBox(width: 4),
            Text(
              c.speedTestMbps == null
                  ? 'تست سرعت'
                  : '${c.speedTestMbps!.toStringAsFixed(1)} Mbps',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpeedItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String speedText;
  final String totalText;

  const SpeedItem({
    super.key,
    required this.icon,
    required this.color,
    required this.speedText,
    required this.totalText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              speedText,
              textDirection: TextDirection.ltr,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'کل: $totalText',
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 11, color: kMutedText),
        ),
      ],
    );
  }
}

/// نمودار سرعت زنده — دانلود آبی، آپلود سبز.
class SpeedGraphPainter extends CustomPainter {
  final List<double> dl;
  final List<double> ul;

  SpeedGraphPainter({required this.dl, required this.ul});

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = [
      ...dl,
      ...ul,
      1024.0,
    ].reduce((a, b) => a > b ? a : b);

    void drawSeries(List<double> data, Color color) {
      if (data.length < 2) return;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke;
      final path = Path();
      final stepX = size.width / (data.length - 1);
      for (var i = 0; i < data.length; i++) {
        final x = i * stepX;
        final y = size.height -
            (data[i] / maxVal).clamp(0.0, 1.0) * (size.height - 4) -
            2;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }

    drawSeries(dl, kAccent);
    drawSeries(ul, kSuccessGreen);
  }

  @override
  bool shouldRepaint(covariant SpeedGraphPainter oldDelegate) => true;
}

// ---------------------------------------------------------------------------
// بنر بروزرسانی
// ---------------------------------------------------------------------------

class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.downloadProgress != null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(controller.downloadStatus,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: controller.downloadProgress,
                  minHeight: 8,
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'نسخهٔ جدید ${controller.availableVersion} موجود است',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => showDownloadSheet(context),
                      child: const Text('دانلود و نصب'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => controller.updateSetting(
                      () => controller.availableVersion = '',
                    ),
                    child: const Text('بعداً'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// حالت خالی
// ---------------------------------------------------------------------------

class EmptyServersCard extends StatelessWidget {
  const EmptyServersCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: _cardSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.dns_outlined, size: 48, color: Color(0xFFBDBDBD)),
          const SizedBox(height: 12),
          const Text(
            'هنوز سروری اضافه نشده است',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'لینک اشتراک یا کانفیگ خود را از کلیپ‌بورد یا دوربین اضافه کنید',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: kMutedText),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => showAddChooser(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('افزودن سرور یا اشتراک'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نوار فیلتر و جستجو
// ---------------------------------------------------------------------------

class FilterBar extends StatelessWidget {
  const FilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final codes = <String>{};
    for (final s in c.servers) {
      final code = s.countryCode.trim().toUpperCase();
      if (code.length == 2 && code != '??') codes.add(code);
    }
    final sortedCodes = codes.toList()
      ..sort((a, b) => (kCountryNames[a] ?? a).compareTo(kCountryNames[b] ?? b));

    final failedCount = c.servers.where((s) {
      final p = s.pingFor(PingMode.real);
      return p != null && p <= 0 && s.id != c.selectedServerId;
    }).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'تست پینگ همه‌ی سرورها',
                icon: const Icon(Icons.speed_rounded, size: 20),
                onPressed: c.isTestingAll ? null : () => c.testAllPings(),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _SearchField(),
              ),
              if (failedCount > 0) ...[
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'حذف $failedCount سرور خطا/تایم‌اوت',
                  icon: const Icon(Icons.auto_delete_outlined, size: 20),
                  onPressed: () {
                    final removed = c.removeFailedServers();
                    c.showSnack('$removed سرور خراب از لیست حذف شد');
                  },
                ),
              ],
            ],
          ),
          if (sortedCodes.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text('همه (${c.servers.length})',
                          style: const TextStyle(fontSize: 12)),
                      selected: c.countryFilter == 'ALL',
                      onSelected: (_) => c.setCountryFilter('ALL'),
                    ),
                  ),
                  for (final code in sortedCodes)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(
                          '${flagOf(code)} ${kCountryNames[code] ?? code}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: c.countryFilter == code,
                        onSelected: (_) => c.setCountryFilter(
                            c.countryFilter == code ? 'ALL' : code),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField();

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _searchController,
      onChanged: (v) => controller.setSearchQuery(v.trim()),
      decoration: InputDecoration(
        hintText: 'جستجوی سرور یا پروتکل...',
        filled: true,
        fillColor: _cardSurface(context),
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        suffixIcon: controller.searchQuery.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  _searchController.clear();
                  controller.setSearchQuery('');
                },
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// هدر گروه سرورها
// ---------------------------------------------------------------------------

class GroupHeader extends StatelessWidget {
  final GroupHeaderRow row;
  const GroupHeader({super.key, required this.row});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final sub = row.sub;
    final urgentExpiry = sub == null ? '' : expiryBadge(sub.expireSec, DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _cardSurface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _cardBorder(context)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: row.collapsed ? 'باز کردن' : 'بستن',
                icon: Icon(row.collapsed
                    ? Icons.chevron_left_rounded
                    : Icons.expand_more_rounded),
                onPressed: () => c.toggleGroupCollapsed(row.id),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => c.toggleGroupCollapsed(row.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              sub == null
                                  ? '${row.count} سرور'
                                  : '${row.count} سرور  •  ${fmtAgo(sub.updatedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: kMutedText),
                            ),
                          ),
                          if (urgentExpiry.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: kBadRed.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                urgentExpiry,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: kBadRed,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (row.testing)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                IconButton(
                  tooltip: 'تست پینگ این بخش',
                  icon: const Icon(Icons.speed_rounded, size: 20),
                  onPressed: () async {
                    await c.testGroupPings(row.id, c.serversForGroup(row.id));
                    if (context.mounted) await showReportIfAny(context);
                  },
                ),
              if (sub != null)
                sub.isUpdating
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        tooltip: 'بروزرسانی اشتراک',
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        onPressed: () async {
                          await c.updateSubscription(sub);
                          if (context.mounted) await showReportIfAny(context);
                        },
                      ),
              PopupMenuButton<String>(
                tooltip: 'گزینه‌ها',
                icon: const Icon(Icons.more_vert_rounded, size: 20),
                onSelected: (v) async {
                  if (v == 'sort') {
                    c.toggleGroupSorted(row.id);
                  }
                  if (v == 'country') {
                    await c.toggleGroupByCountry(
                        row.id, c.serversForGroup(row.id));
                  }
                  if (sub != null && v == 'pin') {
                    sub.pinned = !sub.pinned;
                    c.rebuild();
                    await c.persist();
                  }
                  if (!context.mounted) return;
                  if (sub != null && v == 'interval') {
                    showIntervalSheet(context, sub);
                  }
                  if (sub != null && v == 'qr') {
                    showQrShareSheet(
                      context,
                      'QR Code اشتراک',
                      sub.name,
                      sub.url,
                    );
                  }
                  if (sub != null && v == 'copy') {
                    Clipboard.setData(ClipboardData(text: sub.url));
                    c.showSnack('لینک اشتراک کپی شد');
                  }
                  if (sub != null && v == 'delete') {
                    await c.deleteSubscription(sub);
                  }
                  if (sub == null && v == 'delete_manual') {
                    await c.deleteManualServers();
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'sort',
                    child: Text(row.sorted
                        ? 'بازگشت به ترتیب اولیه'
                        : 'مرتب‌سازی بر اساس پینگ'),
                  ),
                  PopupMenuItem<String>(
                    value: 'country',
                    child: Text(row.byCountry
                        ? 'گروه‌بندی: بدون کشور'
                        : 'گروه‌بندی: بر اساس کشور'),
                  ),
                  if (sub != null) ...[
                    PopupMenuItem<String>(
                      value: 'pin',
                      child: Text(sub.pinned
                          ? 'برداشتن پین اشتراک'
                          : 'پین کردن اشتراک بالای لیست'),
                    ),
                    PopupMenuItem<String>(
                      value: 'interval',
                      child: Text(
                          'زمان آپدیت خودکار (${sub.updateIntervalHours} ساعت)'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'qr',
                      child: Text('نمایش QR Code اشتراک'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'copy',
                      child: Text('کپی لینک'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Text('حذف اشتراک'),
                    ),
                  ] else ...[
                    const PopupMenuItem<String>(
                      value: 'delete_manual',
                      child: Text('حذف همه سرورهای دستی'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نوار مصرف اشتراک
// ---------------------------------------------------------------------------

class UsageBarTile extends StatelessWidget {
  final SubscriptionItem sub;
  const UsageBarTile({super.key, required this.sub});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final used = sub.usedBytes;
    final total = sub.totalBytes;
    final unlimited = total <= 0;
    final ratio = unlimited ? 1.0 : (used / total).clamp(0.0, 1.0).toDouble();
    final usageText =
        unlimited ? 'نامحدود' : '${fmtBytes(used)} / ${fmtBytes(total)}';
    var expiry = 'بدون انقضا';
    if (sub.expireSec > 0) {
      final days = DateTime.fromMillisecondsSinceEpoch(sub.expireSec * 1000)
          .difference(DateTime.now())
          .inDays;
      expiry = days >= 0 ? '$days روز' : 'منقضی';
    }
    return Container(
      color: scheme.primary.withValues(alpha: 0.05),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Row(
        children: [
          Expanded(child: UsageBar(ratio: ratio, text: usageText)),
          const SizedBox(width: 10),
          Text(
            expiry,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class UsageBar extends StatelessWidget {
  final double ratio;
  final String text;
  const UsageBar({super.key, required this.ratio, required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 22,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: scheme.primary.withValues(alpha: 0.08),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              heightFactor: 1,
              child:
                  Container(color: scheme.primary.withValues(alpha: 0.24)),
            ),
          ),
          Text(
            text,
            textDirection: TextDirection.ltr,
            style:
                const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// سرتیتر کشور
// ---------------------------------------------------------------------------

class CountryTile extends StatelessWidget {
  final String code;
  final int count;
  const CountryTile({super.key, required this.code, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _isDark(context)
          ? Colors.white.withValues(alpha: 0.04)
          : const Color(0xFFF8FAFC),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        children: [
          Text(flagOf(code), style: const TextStyle(fontSize: 17)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              code == '??' ? 'نامشخص' : (kCountryNames[code] ?? code),
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(fontSize: 12, color: kMutedText),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ردیف سرور
// ---------------------------------------------------------------------------

Color pingTone(int? ping) {
  if (ping == null) return kMutedText;
  if (ping <= 0) return kMutedText;
  return kAccent;
}

class ServerTile extends StatelessWidget {
  final ServerItem server;
  final bool last;
  const ServerTile({super.key, required this.server, required this.last});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final isSelected = server.id == c.selectedServerId;
    final isFav = c.isFav(server);
    final ping = server.pingFor(PingMode.real);
    final tone = pingTone(ping);
    final isDark = _isDark(context);
    final selectedBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : kAccent.withValues(alpha: 0.07);
    final indicatorColor = isDark ? Colors.white : kAccent;
    final divider = _cardBorder(context);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: isSelected ? selectedBg : Colors.transparent,
        child: InkWell(
          onLongPress: () => showServerActionsSheet(context, server),
          onTap: () => c.selectServer(server),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: isSelected
                    ? BorderSide(color: indicatorColor, width: 3.5)
                    : BorderSide.none,
                bottom: last
                    ? BorderSide.none
                    : BorderSide(color: divider, width: 1),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                Text(flagOf(server.countryCode),
                    style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        server.remark,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        server.protocol.toUpperCase(),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  ping == null ? '' : (ping <= 0 ? 'خطا' : '$ping ms'),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: tone),
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 44, height: 44),
                  icon: Icon(
                    isFav ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 26,
                    color: isFav ? kAccent : kMutedText,
                  ),
                  onPressed: () => c.toggleFavorite(server),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: isDark ? Colors.white38 : Colors.black38,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

