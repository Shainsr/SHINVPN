part of 'app_controller.dart';

/// قابلیت‌های نسخهٔ ۱٫۳+: اتصال هوشمند، پینگ زنده، تست سرعت،
/// watcher شبکه، ثبت مصرف، import فایل و هماهنگ‌ساز وضعیت اتصال.
extension FeatureOps on AppController {
  // ---------------------------------------------------------------------------
  // هماهنگ‌ساز وضعیت اتصال — رفع باگ «قطع نمی‌شود / دایره تغییر نمی‌کند».
  //
  // اگر EventChannel وضعیت پلاگین به‌هر دلیل رویدادی نفرستد، این حلقه با
  // پروب واقعی (getConnectedServerDelay) وضعیت را هر ۲ ثانیه تصحیح می‌کند:
  // * در انتظار اتصال → اگر سرویس زنده بود، وضعیت CONNECTED همگام می‌شود.
  // * در انتظار قطع → اگر سرویس مرده بود، DISCONNECTED تأیید و اگر زنده
  //   بود، یک توقف دیگر صادر می‌شود.
  // ---------------------------------------------------------------------------

  void _startStateWatchdog() {
    _stateWatchdogTimer ??= Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_reconcileConnectionState());
    });
  }

  Future<void> _reconcileConnectionState() async {
    final known = engine.rawStatus.state;
    final waitingConnect = pendingTarget == true;
    final waitingDisconnect =
        pendingTarget == false || known == 'DISCONNECTING';

    if (known == 'CONNECTED' && !waitingDisconnect) {
      _connectPendingTicks = 0;
      return; // همه‌چیز همگام است
    }
    if (!waitingConnect && !waitingDisconnect) {
      _connectPendingTicks = 0;
      return;
    }

    // پروب واقعی: فقط سرویس در حال اجرا جواب مثبت می‌دهد.
    int probe;
    try {
      probe = await engine
          .connectedDelay(pingTestUrl)
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      probe = -1;
    }
    final alive = probe > 0;

    if (waitingConnect) {
      if (alive && known != 'CONNECTED') {
        // سرویس واقعاً متصل است ولی رویداد وضعیت نرسیده — همگام‌سازی
        engine.overrideState('CONNECTED');
        showSnack('اتصال برقرار شد ✅');
      } else if (!alive && known != 'CONNECTED') {
        _connectPendingTicks++;
        if (_connectPendingTicks > 15) {
          // ۳۰ ثانیه بدون تأیید — نیت اتصال لغو می‌شود
          pendingTarget = null;
          _connectPendingTicks = 0;
          rebuild();
        }
      }
      return;
    }

    if (waitingDisconnect) {
      if (!alive) {
        if (known != 'DISCONNECTED') {
          engine.overrideState('DISCONNECTED');
          pendingTarget = null;
          rebuild();
        }
      } else {
        // سرویس هنوز زنده است — یک توقف دیگر
        try {
          await engine.stop();
        } catch (_) {}
      }
    }
  }

  // ---------------------------------------------------------------------------
  // اتصال هوشمند: سریع‌ترین سرور پینگ‌دار (در نبود پینگ، تست سریع ۱۲ سرور)
  // ---------------------------------------------------------------------------

  Future<void> smartConnect() async {
    if (isFindingFastest || isTestingAll || vpnBusy) return;
    if (servers.isEmpty) {
      showSnack('لطفاً ابتدا یک سرور اضافه کنید');
      return;
    }
    if (isConnected || isConnecting) {
      await findFastest();
      return;
    }
    isFindingFastest = true;
    rebuild();
    try {
      var best = bestRankedServer();
      if (best == null) {
        final sample = servers.take(12).toList();
        showSnack('تست سریع ${sample.length} سرور…');
        await ping.measureBatch(pingSettings, sample, (srv, ms) {
          srv.pings[PingMode.real.name] = ms;
        });
        rebuild();
        best = bestRankedServer();
      }
      if (best == null) {
        showSnack('هیچ سروری پاسخ نداد — اتصال برقرار نشد');
        return;
      }
      selectedServerId = best.id;
      _selectedCache = best;
      rebuild();
      await persist();
      showSnack('سرور انتخاب شد: ${best.remark}');
      await toggleVpn();
    } finally {
      isFindingFastest = false;
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // نشانگر کیفیت زنده: پینگ سرور فعال هر ۳۰ ثانیه
  // ---------------------------------------------------------------------------

  void _startLivePing() {
    if (_livePingRunning) return;
    _livePingRunning = true;
    livePingMs = null;
    unawaited(_livePingLoop());
  }

  void _stopLivePing() {
    _livePingRunning = false;
    livePingMs = null;
  }

  Future<void> _livePingLoop() async {
    while (_livePingRunning) {
      await Future.delayed(const Duration(seconds: 30));
      if (!_livePingRunning || !isConnected) break;
      try {
        final ms = await engine
            .connectedDelay(pingTestUrl)
            .timeout(Duration(seconds: pingTimeoutSec));
        livePingMs = ms > 0 ? ms : -1;
      } catch (_) {
        livePingMs = -1;
      }
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // تست سرعت واقعی داخل تونل (دانلود فایل Cloudflare)
  // ---------------------------------------------------------------------------

  Future<void> runSpeedTest() async {
    if (!isConnected) {
      showSnack('برای تست سرعت ابتدا متصل شوید');
      return;
    }
    if (_speedTesting) return;
    _speedTesting = true;
    speedTestMbps = null;
    speedTestProgress = 0.0;
    _speedChunks = 0;
    rebuild();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client
          .getUrl(Uri.parse(kSpeedTestUrl))
          .timeout(const Duration(seconds: 12));
      final resp = await req.close().timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) {
        throw 'کد پاسخ سرور: ${resp.statusCode}';
      }
      var received = 0;
      final sw = Stopwatch()..start();
      await for (final chunk in resp) {
        received += chunk.length;
        speedTestProgress = (received / 25000000).clamp(0.0, 1.0);
        if (++_speedChunks % 6 == 0) rebuild();
        if (sw.elapsedMilliseconds > 15000) break;
      }
      sw.stop();
      if (received > 100000 && sw.elapsedMilliseconds > 400) {
        speedTestMbps =
            received * 8 / (sw.elapsedMilliseconds / 1000) / 1000000.0;
        speedTestProgress = null;
        rebuild();
        showSnack('سرعت دانلود: ${speedTestMbps!.toStringAsFixed(1)} Mbps');
      } else {
        throw 'داده‌ی کافی دریافت نشد';
      }
    } catch (e) {
      speedTestMbps = null;
      speedTestProgress = null;
      rebuild();
      showSnack('تست سرعت ناموفق بود: $e');
    } finally {
      _speedTesting = false;
      client.close(force: true);
      rebuild();
    }
  }

  // ---------------------------------------------------------------------------
  // watcher شبکه: احیای تونل مرده بعد از جابه‌جایی شبکه + اتصال خودکار
  // ---------------------------------------------------------------------------

  Future<void> startNetworkWatcher() async {
    if (_networkWatchStarted) return;
    _networkWatchStarted = true;
    try {
      Connectivity().onConnectivityChanged.listen((results) {
        final list = results.toList();
        final r =
            list.isEmpty ? ConnectivityResult.none : list.first;
        unawaited(_onNetworkChanged(r));
      });
    } catch (_) {}
  }

  Future<void> _onNetworkChanged(ConnectivityResult r) async {
    if (r == ConnectivityResult.none) return;
    await Future.delayed(const Duration(seconds: 2));
    if (autoConnectUnsafe &&
        !isConnected &&
        !isConnecting &&
        !vpnBusy &&
        pendingTarget == null &&
        selectedServer != null) {
      await toggleVpn();
      return;
    }
    if (!isConnected) return;
    // تونل ممکن است بعد از جابه‌جایی Wi-Fi↔دیتا مرده باشد
    final alive = await ping.measureThroughTunnel(PingSettings(
      url: pingTestUrl,
      timeoutSec: 4,
      bestOfTwo: false,
      allowInsecure: allowInsecure,
    ));
    if (alive <= 0 && isConnected && !vpnBusy && pendingTarget == null) {
      showSnack('اتصال پس از تغییر شبکه قطع شده بود — در حال احیا…');
      await reconnectIfNeeded();
    }
  }

  // ---------------------------------------------------------------------------
  // import فایل باز‌شده با برنامه (Open with SHIN)
  // ---------------------------------------------------------------------------

  Future<void> consumePendingFileImport() async {
    try {
      final text =
          await kQuickControlsChannel.invokeMethod<String>(
              'takePendingFileImport');
      if (text != null && text.trim().isNotEmpty) {
        await processInput(text);
      }
    } catch (_) {}
  }
}
