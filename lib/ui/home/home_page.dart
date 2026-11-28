import 'dart:async';

import 'package:flutter/material.dart';

import '../../controller/app_controller.dart';
import '../../controller/instance.dart';
import '../../core/constants.dart';
import '../../core/countries.dart';
import '../../models/server_item.dart';
import '../../models/subscription_item.dart';
import '../onboarding.dart';
import 'home_widgets.dart';

/// کلید ScaffoldMessenger برای نمایش toast از داخل کنترلر بدون context.
final GlobalKey<ScaffoldMessengerState> homeMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    controller.attachStatusListener();
    controller.toast.addListener(_onToast);
    kQuickControlsChannel.setMethodCallHandler((call) async {
      if (call.method == 'quickToggleVpn') {
        await controller.toggleVpn();
      } else if (call.method == 'safeDisconnectVpn') {
        if (controller.isConnected || controller.isConnecting) {
          await controller.stopVpn();
        }
      }
    });
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    await controller.init();
    unawaited(controller.startNetworkWatcher());
    unawaited(controller.consumePendingFileImport());
    await _maybeShowOnboarding();
  }

  Future<void> _maybeShowOnboarding() async {
    final done = controller.storage.prefsSync.getBool('onboarding_done') ?? false;
    if (done || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const OnboardingScreen(),
      fullscreenDialog: true,
    ));
  }

  void _onToast() {
    final msg = controller.toast.value;
    if (msg == null || msg.isEmpty) return;
    homeMessengerKey.currentState?.showSnackBar(SnackBar(
      content: Text(msg, textDirection: TextDirection.rtl),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
    controller.toast.value = null;
  }

  @override
  void dispose() {
    controller.toast.removeListener(_onToast);
    controller.detachStatusListener();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // ساخت ردیف‌های لیست اصلی — همه در یک ListView.builder برای lazy build
  // ---------------------------------------------------------------------------

  List<HomeRow> _buildRows() {
    final c = controller;
    final rows = <HomeRow>[const TopAreaRow()];
    if (c.availableVersion.isNotEmpty) {
      rows.add(const UpdateBannerRow());
    }
    if (c.servers.isEmpty) {
      rows.add(const NoServersRow());
      return rows;
    }
    rows.add(const FilterRow());
    if (c.hideServerList) return rows;

    final q = c.searchQuery.toLowerCase();
    final isFiltering = q.isNotEmpty || c.countryFilter != 'ALL';
    final filtered = c.servers.where((s) {
      if (c.countryFilter != 'ALL' &&
          s.countryCode.toUpperCase() != c.countryFilter) {
        return false;
      }
      // سرورهای خراب فقط پنهان می‌شوند و هرگز حذف نمی‌شوند
      final pingNow = s.pingFor(PingMode.real);
      if (c.hideDeadServers &&
          pingNow != null &&
          pingNow <= 0 &&
          s.id != c.selectedServerId) {
        return false;
      }
      if (q.isNotEmpty &&
          !s.remark.toLowerCase().contains(q) &&
          !s.protocol.toLowerCase().contains(q) &&
          !s.subName.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    final grouped = <String, List<ServerItem>>{};
    for (final server in filtered) {
      grouped.putIfAbsent(server.subId, () => <ServerItem>[]).add(server);
    }

    // علاقه‌مندی‌ها همیشه بالای لیست
    final favServers = filtered.where(c.isFav).toList();
    if (favServers.isNotEmpty) {
      _addGroup(rows, id: 'favorites', title: '⭐ علاقه‌مندی‌ها', servers: favServers);
    }
    final manual = grouped['manual'] ?? const <ServerItem>[];
    if (manual.isNotEmpty) {
      _addGroup(rows, id: 'manual', title: 'سرورهای دستی', servers: manual);
    }
    for (final sub in c.orderedSubscriptions) {
      final list = grouped[sub.id] ?? const <ServerItem>[];
      if (isFiltering && list.isEmpty) continue;
      _addGroup(
        rows,
        id: sub.id,
        title: sub.name,
        sub: sub,
        servers: list,
      );
    }
    return rows;
  }

  void _addGroup(
    List<HomeRow> rows, {
    required String id,
    required String title,
    SubscriptionItem? sub,
    required List<ServerItem> servers,
  }) {
    final c = controller;
    final collapsed = c.collapsedGroups.contains(id);
    final sorted = c.sortedGroups.contains(id);
    final byCountry = c.countryGroups.contains(id);
    rows.add(GroupHeaderRow(
      id: id,
      title: title,
      sub: sub,
      count: servers.length,
      collapsed: collapsed,
      sorted: sorted,
      byCountry: byCountry,
      testing: c.isGroupTesting(id),
    ));
    if (collapsed) return;
    if (sub != null) {
      rows.add(UsageRow(sub));
    }
    if (byCountry) {
      final buckets = <String, List<ServerItem>>{};
      for (final s in servers) {
        final code = s.countryCode.isEmpty ? '??' : s.countryCode.toUpperCase();
        buckets.putIfAbsent(code, () => <ServerItem>[]).add(s);
      }
      final keys = buckets.keys.toList()
        ..sort((a, b) {
          if (a == '??') return 1;
          if (b == '??') return -1;
          return (kCountryNames[a] ?? a).compareTo(kCountryNames[b] ?? b);
        });
      for (final key in keys) {
        final items = c.orderServers(buckets[key]!, sorted: sorted);
        rows.add(CountryHeaderRow(code: key, count: items.length));
        for (var i = 0; i < items.length; i++) {
          rows.add(ServerRow(items[i], last: i == items.length - 1));
        }
      }
    } else {
      final items = c.orderServers(servers, sorted: sorted);
      for (var i = 0; i < items.length; i++) {
        rows.add(ServerRow(items[i], last: i == items.length - 1));
      }
    }
  }

  Widget _buildRow(BuildContext context, HomeRow row) {
    switch (row) {
      case TopAreaRow():
        return const TopArea();
      case UpdateBannerRow():
        return const UpdateBanner();
      case NoServersRow():
        return const EmptyServersCard();
      case FilterRow():
        return const FilterBar();
      case final GroupHeaderRow r:
        return GroupHeader(row: r);
      case final UsageRow u:
        return UsageBarTile(sub: u.sub);
      case final CountryHeaderRow ch:
        return CountryTile(code: ch.code, count: ch.count);
      case final ServerRow sr:
        return ServerTile(server: sr.server, last: sr.last);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final rows = _buildRows();
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0xFF3730A3), Color(0xFF3730A3)]
                    : const [Color(0xFFF4F5F8), Color(0xFFE9ECF2)],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  const HomeHeader(),
                  if (controller.isTestingAll)
                    LinearProgressIndicator(
                      value: controller.pingTestsTotal == 0
                          ? null
                          : controller.pingTestsCompleted /
                              controller.pingTestsTotal,
                      minHeight: 2,
                    ),
                  Expanded(
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: rows.length,
                      itemBuilder: (context, i) => _buildRow(context, rows[i]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
