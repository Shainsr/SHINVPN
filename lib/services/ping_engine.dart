import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/server_item.dart';
import '../services/vpn_engine.dart';
import 'config_builder.dart';

/// تنظیمات لحظه‌ای تست پینگ؛ کنترلر از روی تنظیمات فعلی می‌سازد.
class PingSettings {
  final String url;
  final int timeoutSec;
  final bool headMode;
  final bool bestOfTwo;
  final bool allowInsecure;
  final bool keepRouting;

  const PingSettings({
    required this.url,
    required this.timeoutSec,
    required this.headMode,
    required this.bestOfTwo,
    required this.allowInsecure,
    required this.keepRouting,
  });

  Duration get timeout => Duration(seconds: timeoutSec);

  Uri? get parsedUrl {
    final u = Uri.tryParse(url.trim());
    if (u == null || (u.scheme != 'https' && u.scheme != 'http')) return null;
    return u;
  }
}

/// موتور تست پینگ واقعی (Via Proxy).
///
/// برای تست دسته‌ای، یک هستهٔ موقت با یک inbound HTTP مستقل به‌ازای هر سرور
/// راه‌اندازی می‌شود و همهٔ سرورها با concurrency موازی تست می‌شوند — همان
/// رویکرد v2rayNG. برای تستِ یک سرورِ تکی هم از همان مسیر استفاده می‌شود تا
/// کد یکپارچه بماند.
class PingEngine {
  static const int httpWorkers = 16;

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

  /// تست یک سرور تکی:
  /// * اگر متصل باشیم و همان سرور فعال باشد → از داخل تونل.
  /// * در غیر این صورت → هستهٔ موقت تک-سرویسی.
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
        final ms = await _engine
            .connectedDelay(s.url)
            .timeout(s.timeout);
        return ms > 0 ? ms : -1;
      } catch (_) {
        return -1;
      }
    }
    var out = -1;
    await measureBatch(s, [server], (server, ms) => out = ms);
    return out;
  }

  /// تست دسته‌ای: یک هستهٔ موقت با N inbound/outbound جفتی.
  Future<void> measureBatch(
    PingSettings s,
    List<ServerItem> list,
    void Function(ServerItem server, int ms) onResult,
  ) async {
    final portOf = <String, int>{};
    final inbounds = <Map<String, dynamic>>[];
    final outbounds = <Map<String, dynamic>>[];
    final rules = <Map<String, dynamic>>[];
    var port = 21000;
    var index = 0;
    for (final server in list) {
      try {
        final cfg = jsonDecode(buildLightweightPingConfig(
          server.fullJsonConfig,
          allowInsecure: s.allowInsecure,
          keepRouting: s.keepRouting,
        ));
        final outs = cfg is Map ? cfg['outbounds'] : null;
        if (outs is! List || outs.isEmpty || outs.first is! Map) {
          onResult(server, -1);
          continue;
        }
        final out = Map<String, dynamic>.from(outs.first as Map);
        out['tag'] = 'o$index';
        out.remove('mux'); // مثل v2rayNG: تست بدون Mux
        inbounds.add({
          'tag': 'i$index',
          'listen': '127.0.0.1',
          'port': port,
          'protocol': 'http',
          'settings': <String, dynamic>{},
        });
        outbounds.add(out);
        rules.add({
          'type': 'field',
          'inboundTag': ['i$index'],
          'outboundTag': 'o$index',
        });
        portOf[server.id] = port;
        port++;
        index++;
      } catch (_) {
        onResult(server, -1);
      }
    }
    if (portOf.isEmpty) return;

    outbounds.add({'tag': 'direct', 'protocol': 'freedom', 'settings': {}});
    final config = {
      'log': {'loglevel': 'warning'},
      'inbounds': inbounds,
      'outbounds': outbounds,
      'routing': {'domainStrategy': 'AsIs', 'rules': rules},
    };

    final url = s.parsedUrl;
    final timeout = s.timeout;
    final targets = list.where((srv) => portOf.containsKey(srv.id)).toList();
    _engine.pingCoreActive = true;
    var started = false;
    try {
      await _engine.start(
        remark: 'ping',
        config: jsonEncode(config),
        proxyOnly: true,
      );
      started = true;
      // صبر تا CONNECTED هستهٔ موقت (جای تأخیر ثابت ۸۰۰ms نسخهٔ قبل).
      final ready = await _engine.waitForState('CONNECTED', ms: 2500);
      if (!ready) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
      if (url == null) {
        for (final srv in targets) {
          onResult(srv, -1);
        }
        return;
      }
      var next = 0;
      Future<void> worker() async {
        while (next < targets.length) {
          final server = targets[next++];
          final ms = await _httpDelayViaPort(url, portOf[server.id]!, timeout, s);
          onResult(server, ms);
        }
      }

      await Future.wait([
        for (var i = 0; i < min(httpWorkers, targets.length); i++) worker(),
      ]);
    } catch (_) {
      if (!started) {
        for (final srv in targets) {
          onResult(srv, -1);
        }
      }
    } finally {
      if (started) {
        try {
          await _engine.stop();
        } catch (_) {}
      }
      _engine.pingCoreActive = false;
    }
  }

  Future<int> _httpDelayViaPort(
    Uri url,
    int port,
    Duration timeout,
    PingSettings s,
  ) async {
    final client = HttpClient()..connectionTimeout = timeout;
    client.findProxy = (_) => 'PROXY 127.0.0.1:$port';
    final sw = Stopwatch()..start();
    try {
      final req = await (s.headMode
              ? client.openUrl('HEAD', url)
              : client.getUrl(url))
          .timeout(timeout);
      req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      final res = await req.close().timeout(timeout);
      await res.drain<void>().timeout(timeout);
      sw.stop();
      if (res.statusCode >= 200 && res.statusCode < 400) {
        return max(1, sw.elapsedMilliseconds);
      }
      return -1;
    } catch (_) {
      return -1;
    } finally {
      client.close(force: true);
    }
  }
}
