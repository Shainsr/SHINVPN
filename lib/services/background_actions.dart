import 'package:flutter/widgets.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';

// ---------------------------------------------------------------------------
// نقاط ورود اجرای بی‌صدا در پس‌زمینه (نوتیفیکیشن، ویجت و Quick Settings).
// نام این توابع با کد Kotlin هماهنگ است — تغییر ندهید.
// ---------------------------------------------------------------------------

@pragma('vm:entry-point')
Future<void> vpnBackgroundDisconnect() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  final v2ray = V2ray(
    onStatusChanged: (status) async {
      final connected = status.state == 'CONNECTED';
      await prefs.setBool('bg_vpn_connected', connected);
      try {
        await kQuickControlsChannel.invokeMethod('setConnectionState', {
          'connected': connected,
          'status': status.state,
        });
      } catch (_) {}
    },
  );

  try {
    await v2ray.initialize(
      notificationIconResourceType: 'drawable',
      notificationIconResourceName: 'ic_notification_vpn',
    );
    await prefs.setBool('bg_vpn_connected', false);
    try {
      await kQuickControlsChannel.invokeMethod('setConnectionState', {
        'connected': false,
        'status': 'DISCONNECTED',
      });
    } catch (_) {}
    await v2ray.stopV2Ray();
    await Future.delayed(const Duration(milliseconds: 250));
  } catch (_) {}

  try {
    await kQuickControlsChannel.invokeMethod('backgroundTaskDone');
  } catch (_) {}
}

@pragma('vm:entry-point')
Future<void> vpnBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isConnected = prefs.getBool('bg_vpn_connected') ?? false;
  final config = prefs.getString('native_ready_config') ?? '';
  final remark = prefs.getString('native_ready_remark') ?? 'SHIN Server';
  final isProxyOnly = prefs.getBool('isProxyOnly') ?? false;

  final v2ray = V2ray(
    onStatusChanged: (status) async {
      final connected = status.state == 'CONNECTED';
      await prefs.setBool('bg_vpn_connected', connected);
      try {
        await kQuickControlsChannel.invokeMethod('setConnectionState', {
          'connected': connected,
          'status': status.state,
        });
      } catch (_) {}
    },
  );

  try {
    await v2ray.initialize(
      notificationIconResourceType: 'drawable',
      notificationIconResourceName: 'ic_notification_vpn',
    );
    if (isConnected) {
      await prefs.setBool('bg_vpn_connected', false);
      try {
        await kQuickControlsChannel.invokeMethod('setConnectionState', {
          'connected': false,
          'status': 'DISCONNECTED',
        });
      } catch (_) {}
      await v2ray.stopV2Ray();
      await Future.delayed(const Duration(milliseconds: 250));
    } else if (config.isNotEmpty) {
      if (await v2ray.requestPermission()) {
        await v2ray.startV2Ray(
          remark: remark,
          config: config,
          proxyOnly: isProxyOnly,
          blockedApps:
              ((prefs.getStringList('bypassApps') ?? const <String>[]).isEmpty
                  ? null
                  : prefs.getStringList('bypassApps')),
          bypassSubnets: null,
        );
        await Future.delayed(const Duration(milliseconds: 350));
      }
    }
  } catch (_) {}

  try {
    await kQuickControlsChannel.invokeMethod('backgroundTaskDone');
  } catch (_) {}
}
