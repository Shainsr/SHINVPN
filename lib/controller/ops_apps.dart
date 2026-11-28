part of 'app_controller.dart';

extension AppsOps on AppController {
  /// انتخاب خودکار برنامه‌های ایرانی برای خارج از VPN.
  void autoPickIranianApps({bool force = false}) {
    if (iranianAutoDone && !force) return;
    var added = 0;
    for (final app in installedApps) {
      final pkg = app['package']!;
      final matched = isIranianPackage(pkg) || isIranianBankLabel(app['name']!);
      if (matched && bypassApps.add(pkg)) added++;
    }
    iranianAutoDone = true;
    rebuild();
    persist();
    showSnack(added > 0
        ? '$added برنامهٔ ایرانی به‌صورت خودکار خارج از VPN قرار گرفت'
        : 'برنامهٔ ایرانی جدیدی پیدا نشد');
  }

  /// گرفتن فهرست برنامه‌های نصب‌شده از لایهٔ Native.
  Future<void> loadInstalledApps() async {
    try {
      final raw = await kQuickControlsChannel
              .invokeListMethod<dynamic>('getLaunchableApps') ??
          <dynamic>[];
      final apps = <StringMap>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final pkg = (item['package'] ?? '').toString();
        if (pkg.isEmpty) continue;
        apps.add({'name': (item['name'] ?? pkg).toString(), 'package': pkg});
      }
      apps.sort((a, b) =>
          a['name']!.toLowerCase().compareTo(b['name']!.toLowerCase()));
      installedApps = apps;
      autoPickIranianApps();
    } catch (_) {
      showSnack('فهرست برنامه‌ها گرفته نشد');
    }
    appsLoading = false;
    rebuild();
  }

  void setAppsQuery(String q) {
    appsQuery = q;
    rebuild();
  }

  void toggleBypassApp(String pkg, bool enable) {
    if (enable) {
      bypassApps.add(pkg);
    } else {
      bypassApps.remove(pkg);
    }
    rebuild();
    persist();
  }
}
