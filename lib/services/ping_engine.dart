import 'dart:async';
import 'dart:io';

import '../models/server_item.dart';
import '../services/vpn_engine.dart';
import 'config_builder.dart';

/// تنظیمات لحظه‌ای تست پینگ؛ کنترلر از روی تنظیمات فعلی می‌سازد.
class PingSettings {
  final String url;
  final int timeoutSec;
  final bool bestOfTwo;
  final bool allowInsecure;

  const PingSettings({
    required this.url,
    required this.timeoutSec,
    required this.bestOfTwo,
    required this.allowInsecure,
  });

  Duration get timeout => Duration(seconds: timeoutSec);

  Uri? get parsedUrl {
    final u = Uri.tryParse(url.trim());
    if (u == null || (u.scheme != 'https' && u.scheme != 'http')) return null;
    return u;
  }
}

/// موتور تست پینگ — متدولوژی v2rayNG.
///
/// پینگ واقعی هر سرور با تابع بومی هستهٔ Xray (`measureOutboundDelay`) انجام
/// می‌شود؛ یعنی همان عددی که v2rayNG/Happ نشان می‌دهند، نه راند‌تریپ کامل HTTP
/// نسخهٔ قبل که عدد کوچک‌تر (و غیرواقعی‌تر) می‌داد.
/// برای سرورِ متصل، تأخیر از داخل تونل اندازه گرفته می‌شود.
class PingEngine {
  /// تعداد worker موازی تست دسته‌ای — همان پیش‌فرض v2rayNG.
  static const int workers = 6;

  PingEngine(this._engine);

  final VpnEngine _engine;

  /// اندازه‌گیری تأخیر از داخل تونل فعال (فقط برای سرور متصل).
  Future<int> measureThroughTunnel(PingSettings s) async {
    final url = s.parsedUrl;
    if (url == null) return -1;

    final timeout = s.timeout;
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..idleTimeout = const Duration(seconds: 10)
      ..maxConnectionsPerHost = 1;
    final samples = <int>[];
    final attempts = s.bestOfTwo ? 2 : 1;
    try {
      for (var attempt = 0; attempt < attempts; attempt++) {
        try {
          final stopwatch = Stopwatch()..start();
          final request = await client.getUrl(url).timeout(timeout);
          request.persistentConnection = true;
          request.headers.set(HttpHeaders.acceptHeader, '*/*');
          final response = await request.close().timeout(timeout);
          stopwatch.stop();
          final elapsed = stopwatch.elapsedMilliseconds;
          final validStatus = response.statusCode == HttpStatus.ok ||
              response.statusCode == HttpStatus.noContent;
          final keepAlive = response.persistentConnection;
          await response.drain<void>();
          if (validStatus) samples.add(elapsed);
          if (attempt == 0 && !keepAlive) break;
        } catch (_) {
          break;
        }
      }
    } finally {
      client.close(force: true);
    }

    // در حالت Best-of-Two نمونهٔ دوم (reuse شده) نمایش داده می‌شود.
    if (samples.length >= 2) return samples[1];
    return samples.isEmpty ? -1 : samples.first;
  }

  /// پینگ یک سرور تکی با هستهٔ Xray.
  Future<int> measureOne(ServerItem server, PingSettings s) async {
    try {
      final cfg = buildLightweightPingConfig(
        server.fullJsonConfig,
        allowInsecure: s.allowInsecure,
      );
      final ms = await _engine
          .serverDelay(cfg, s.url)
          .timeout(Duration(seconds: s.timeoutSec + 2));
      return ms > 0 ? ms : -1;
    } catch (_) {
      return -1;
    }
  }

  /// تست یک سرور تکی:
  /// * اگر متصل باشیم و همان سرور فعال باشد → از داخل تونل.
  /// * در غیر این صورت → سنجش بومی هسته.
  Future<int> single(
    ServerItem server,
    PingSettings s, {
    required bool connected,
    required bool isActive,
  }) async {
    if (connected && isActive) {
      final viaTunnel = await measureThroughTunnel(s);
      if (viaTunnel > 0) return viaTunnel;
      try {
        final ms = await _engine.connectedDelay(s.url).timeout(s.timeout);
        return ms > 0 ? ms : -1;
      } catch (_) {
        return -1;
      }
    }
    return measureOne(server, s);
  }

  /// تست دسته‌ای با worker pool موازی.
  Future<void> measureBatch(
    PingSettings s,
    List<ServerItem> list,
    void Function(ServerItem server, int ms) onResult,
  ) async {
    if (list.isEmpty) return;
    var next = 0;
    Future<void> worker() async {
      while (next < list.length) {
        final server = list[next++];
        final ms = await measureOne(server, s);
        onResult(server, ms);
      }
    }

    await Future.wait([
      for (var i = 0; i < workers && i < list.length; i++) worker(),
    ]);
  }
}
