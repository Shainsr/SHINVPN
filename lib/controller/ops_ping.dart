part of 'app_controller.dart';

/// گروه‌های در حال تست پینگ.
final Set<String> _testingGroups = <String>{};

extension PingOps on AppController {
  bool isGroupTesting(String id) => _testingGroups.contains(id);

  Future<void> pingSingleServer(ServerItem server, {bool save = true}) async {
    final key = PingMode.real.name;
    if (server.busyPings.contains(key)) return;
    server.busyPings.add(key);
    rebuild();

    var result = -1;
    try {
      result = await ping.single(
        server,
        pingSettings,
        connected: isConnected,
        isActive: server.id == selectedServerId,
      );
      // در تست گروهی، کشور بعد از پایان تست و به‌صورت موازی گرفته می‌شود
      if (result > 0 && save) await _resolveServerCountry(server);
    } catch (_) {
      result = -1;
    } finally {
      server.busyPings.remove(key);
      server.pings[key] = result;
      rebuild();
      if (save) await persist();
    }
  }

  Future<void> testAllPings() async {
    if (isTestingAll || servers.isEmpty) return;
    final queue = isConnected
        ? <ServerItem>[if (selectedServer != null) selectedServer!]
        : List<ServerItem>.from(servers);
    if (isConnected) {
      showSnack('هنگام اتصال فقط سرور فعال تست می‌شود');
    }
    if (queue.isEmpty) return;

    isTestingAll = true;
    pingTestsCompleted = 0;
    pingTestsTotal = queue.length;
    rebuild();

    const batchSize = 40;
    try {
      if (!isConnected) {
        const key = 'real';
        // همهٔ سرورها همزمان نشانگر «در حال پینگ» می‌گیرند
        for (final s in queue) {
          s.busyPings.add(key);
        }
        rebuild();
        for (var i = 0; i < queue.length; i += batchSize) {
          final chunk =
              queue.sublist(i, min(i + batchSize, queue.length));
          await ping.measureBatch(pingSettings, chunk, (srv, ms) {
            srv.busyPings.remove(key);
            srv.pings[PingMode.real.name] = ms;
            pingTestsCompleted++;
            rebuild();
          });
        }
        for (final s in queue) {
          s.busyPings.remove(key);
        }
      } else {
        for (final server in queue) {
          await pingSingleServer(server, save: false);
          pingTestsCompleted++;
          rebuild();
        }
      }
      // کشور سرورهای سالم بعد از تست، به‌صورت موازی مشخص می‌شود
      final healthy =
          queue.where((x) => (x.pingFor(PingMode.real) ?? -1) > 0).toList();
      if (healthy.isNotEmpty) await ensureCountries(healthy);
    } finally {
      for (final s in queue) {
        s.busyPings.remove('real');
      }
      isTestingAll = false;
      rebuild();
      await persist();
    }
  }

  Future<void> testGroupPings(String id, List<ServerItem> list) async {
    if (_testingGroups.contains(id)) return;
    _testingGroups.add(id);
    rebuild();
    const batchSize = 40;
    try {
      if (isConnected) {
        // هنگام اتصال فقط سرور فعال قابل تست است (هسته‌ی VPN در حال استفاده است)
        final active = list.where((s) => s.id == selectedServerId).toList();
        for (final server in active) {
          await pingSingleServer(server, save: false);
        }
      } else {
        for (var i = 0; i < list.length; i += batchSize) {
          final chunk = list.sublist(i, min(i + batchSize, list.length));
          await ping.measureBatch(pingSettings, chunk, (srv, ms) {
            srv.pings[PingMode.real.name] = ms;
          });
          rebuild();
        }
      }
    } finally {
      _testingGroups.remove(id);
      rebuild();
      await persist();
    }
  }

  /// انتخاب سریع‌ترین سرور و اتصال.
  Future<void> findFastest() async {
    if (isFindingFastest) return;
    isFindingFastest = true;
    rebuild();
    try {
      final best = bestRankedServer();
      if (best == null) {
        showSnack('ابتدا تست پینگ را برای سرورها اجرا کنید');
        return;
      }
      if (best.id != selectedServerId) {
        selectedServerId = best.id;
        _selectedCache = best;
        rebuild();
        await persist();
        showSnack('سرور انتخاب شد: ${best.remark}');
      } else {
        showSnack('انتخاب سرور: ${best.remark}');
      }

      if (isConnected || isConnecting) {
        await reconnectIfNeeded();
      } else {
        await toggleVpn();
      }
    } finally {
      isFindingFastest = false;
      rebuild();
    }
  }
}
