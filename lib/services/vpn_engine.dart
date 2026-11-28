import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';

/// پوشش نازک روی هستهٔ V2ray پلاگین.
///
/// * وضعیت اتصال از طریق [status] و [state] به‌صورت ValueNotifier منتشر می‌شود.
/// * [nativeState] وضعیت واقعی را مستقیم از کلاس‌های بومی پلاگین می‌خواند —
///   منبع حقیقت مستقل از EventChannel (رفع باگ «دایره وضعیت تغییر نمی‌کند»).
/// * [serverDelay] همان سنجش بومی هسته (measureOutboundDelay) است —
///   متدولوژی یکسان با v2rayNG برای «پینگ واقعی».
class VpnEngine {
  final ValueNotifier<V2RayStatus> status =
      ValueNotifier<V2RayStatus>(V2RayStatus());
  final ValueNotifier<String> state = ValueNotifier<String>('DISCONNECTED');

  static const MethodChannel _stateChannel =
      MethodChannel('io.shainvpn.client/quick_controls');

  late final V2ray _v2ray = V2ray(onStatusChanged: _onStatus);
  V2RayStatus _raw = V2RayStatus();

  bool get isConnected => state.value == 'CONNECTED';
  bool get isConnecting => state.value == 'CONNECTING';

  void _onStatus(V2RayStatus s) {
    _raw = s;
    // state اول به‌روز می‌شود تا listenerهای status همیشه state تازه ببینند.
    state.value = s.state;
    status.value = s;
  }

  /// آخرین وضعیت خام حتی هنگام فعال بودن تست پینگ.
  V2RayStatus get rawStatus => _raw;

  Future<void> initialize() async {
    await _v2ray.initialize(
      notificationIconResourceType: 'drawable',
      notificationIconResourceName: 'ic_notification_vpn',
    );
  }

  Future<bool> requestPermission() => _v2ray.requestPermission();

  Future<void> start({
    required String remark,
    required String config,
    required bool proxyOnly,
    List<String>? blockedApps,
  }) async {
    await _v2ray.startV2Ray(
      remark: remark,
      config: config,
      proxyOnly: proxyOnly,
      blockedApps: blockedApps,
      bypassSubnets: null,
    );
  }

  Future<void> stop() => _v2ray.stopV2Ray();

  Future<int> connectedDelay(String url) =>
      _v2ray.getConnectedServerDelay(url: url);

  /// وضعیت واقعی سرویس از کلاس‌های بومی پلاگین (CONNECTED/CONNECTING/DISCONNECTED)
  /// یا null اگر کانال در دسترس نباشد.
  Future<String?> nativeState() async {
    try {
      return await _stateChannel
          .invokeMethod<String>('getPluginConnectionState')
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }

  /// پینگ واقعی یک کانفیگ با هستهٔ Xray (بدون اجرای سرویس VPN).
  Future<int> serverDelay(String config, String url) async {
    try {
      final ms = await _v2ray.getServerDelay(config: config, url: url);
      return ms > 0 ? ms : -1;
    } catch (_) {
      return -1;
    }
  }

  Future<String> coreVersion() {
    try {
      return _v2ray.getCoreVersion();
    } catch (_) {
      return Future.value('');
    }
  }

  /// انتظار محدود برای رسیدن به یک وضعیت مشخص.
  Future<bool> waitForState(String target, {int ms = 2500}) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end) && _raw.state != target) {
      await Future.delayed(const Duration(milliseconds: 120));
    }
    return _raw.state == target;
  }

  /// تغییر وضعیت دستی (وقتی EventChannel به‌روزرسانی نمی‌کند یا هنگام قطع).
  void overrideState(String s) {
    _raw = V2RayStatus(state: s);
    state.value = s;
    status.value = _raw;
  }
}
