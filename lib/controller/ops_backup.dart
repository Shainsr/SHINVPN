part of 'app_controller.dart';

extension BackupOps on AppController {
  JsonMap backupData() {
    return {
      'app': 'SHIN',
      'version': kAppVersion,
      'servers': servers.map((e) => e.toJson()).toList(),
      'subscriptions': subscriptions.map((e) => e.toJson()).toList(),
      'dns': selectedDns,
      'bypassIran': true, // همیشه فعال
      'bypassLan': bypassLan,
      'customDirectIps': customDirectIps,
      'customDirectDomains': customDirectDomains,
      'customRoutingName': customRoutingName,
      'enableMux': enableMux,
      'enableTlsFragment': enableTlsFragment,
      'enableAdBlock': enableAdBlock,
      'autoFailover': healthMonitor,
      'enableIPv6': enableIPv6,
    };
  }

  /// ذخیرهٔ پشتیبان در فایل (پوشهٔ Download یا Documents).
  Future<void> exportBackupFile() async {
    try {
      Directory? dir;
      try {
        dir = await getDownloadsDirectory();
      } catch (_) {}
      dir ??= await getApplicationDocumentsDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/shin_backup_$stamp.json');
      await file.writeAsString(jsonEncode(backupData()));
      showSnack('پشتیبان ذخیره شد: ${file.path}');
    } catch (e) {
      showSnack('ذخیره فایل ناموفق بود: $e');
    }
  }

  /// کپی پشتیبان کامل در کلیپ‌بورد.
  void exportBackupClipboard() {
    Clipboard.setData(ClipboardData(text: jsonEncode(backupData())));
    showSnack('پشتیبان کامل در کلیپ‌بورد کپی شد 📋');
  }

  /// بازیابی پشتیبان از متن کپی‌شده (با حذف تکراری‌ها).
  Future<void> importBackupClipboard() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = d?.text?.trim() ?? '';
    if (raw.isEmpty) {
      showSnack('کلیپ‌بورد خالی است!');
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['app'] == 'SHIN') {
        var addedServers = 0;
        var addedSubs = 0;
        final knownServerIds = servers.map((s) => s.id).toSet();
        final knownSubIds = subscriptions.map((s) => s.id).toSet();

        final serverList = decoded['servers'];
        if (serverList is List) {
          for (final s in serverList) {
            try {
              final item = ServerItem.fromJson(JsonMap.from(s));
              if (knownServerIds.add(item.id)) {
                servers.add(item);
                addedServers++;
              }
            } catch (_) {}
          }
        }
        final subList = decoded['subscriptions'];
        if (subList is List) {
          for (final s in subList) {
            try {
              final item = SubscriptionItem.fromJson(JsonMap.from(s));
              if (knownSubIds.add(item.id)) {
                subscriptions.add(item);
                addedSubs++;
              }
            } catch (_) {}
          }
        }
        if (decoded['customDirectIps'] is List) {
          customDirectIps = List<String>.from(decoded['customDirectIps']);
        }
        if (decoded['customDirectDomains'] is List) {
          customDirectDomains = List<String>.from(decoded['customDirectDomains']);
        }
        if (decoded['customRoutingName'] is String) {
          customRoutingName = decoded['customRoutingName'];
        }
        await persist();
        rebuild();
        showSnack(
            'بازیابی شد: $addedServers سرور و $addedSubs اشتراک جدید ✅');
      } else {
        showSnack('فرمت فایل پشتیبان معتبر نیست');
      }
    } catch (_) {
      showSnack('خطا در خواندن فایل پشتیبان');
    }
  }
}
