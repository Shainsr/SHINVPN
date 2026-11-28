part of 'app_controller.dart';

/// قفل هم‌زمانی آپدیت اشتراک‌ها (جای busy-wait نسخهٔ قبل).
Future<void> _subscriptionLock = Future<void>.value();

extension SubscriptionOps on AppController {
  List<SubscriptionItem> get orderedSubscriptions => [
        ...subscriptions.where((s) => s.pinned),
        ...subscriptions.where((s) => !s.pinned),
      ];

  Future<T> _serialized<T>(Future<T> Function() task) {
    final result = _subscriptionLock.then((_) => task());
    _subscriptionLock = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<void> updateSubscription(
    SubscriptionItem sub, {
    bool silent = false,
  }) =>
      _serialized(() => _doUpdateSubscription(sub, silent: silent));

  Future<void> _doUpdateSubscription(
    SubscriptionItem sub, {
    required bool silent,
  }) async {
    if (sub.isUpdating) return;
    sub.isUpdating = true;
    sub.lastError = null;
    rebuild();

    try {
      ImportReport? best;
      FetchResult? bestFetch;
      String? networkError;

      final candidateUrls =
          resolveSubscriptionCandidateUrls(sub.url, sub.fallbackUrl);

      outerLoop:
      for (final targetUrl in candidateUrls) {
        for (final ua in kUserAgents) {
          final res = await fetchSubscription(targetUrl, ua, hwid);
          if (res.error != null) {
            networkError = res.error;
            break;
          }
          if (res.status != 200) {
            best ??= ImportReport()..httpStatus = res.status;
            best.httpStatus = res.status;
            continue;
          }
          final report = buildImport(res.body, subId: sub.id, subName: sub.name);
          report.httpStatus = res.status;
          if (best == null ||
              report.added > best.added ||
              best.httpStatus != 200) {
            best = report;
            bestFetch = res;
          }
          if (report.added > 0 &&
              report.failed == 0 &&
              report.unsupported.isEmpty) {
            break outerLoop;
          }
        }
      }

      if (networkError != null && (best == null || best.added == 0)) {
        sub.isUpdating = false;
        sub.lastError = 'خطای شبکه یا عدم دسترسی به لینک';
        rebuild();
        if (!silent) showSnack('خطا در دریافت سابسکریپشن «${sub.name}» ❌');
        return;
      }

      final report = best ?? ImportReport();

      if (report.added > 0) {
        final prev = selectedServer;
        final prevWasInThisSub = prev != null && prev.subId == sub.id;
        final prevRawUrl = prev?.rawUrl;
        final prevRemark = prev?.remark;

        servers.removeWhere((s) => s.subId == sub.id);
        servers.addAll(report.servers);
        _selectedCache = null;

        if (prevWasInThisSub) {
          ServerItem? matched;
          if (prevRawUrl != null && prevRawUrl.isNotEmpty) {
            for (final s in report.servers) {
              if (s.rawUrl == prevRawUrl) {
                matched = s;
                break;
              }
            }
          }
          if (matched == null && prevRemark != null) {
            for (final s in report.servers) {
              if (s.remark == prevRemark) {
                matched = s;
                break;
              }
            }
          }
          if (matched != null) selectedServerId = matched.id;
        }
        if (!servers.any((s) => s.id == selectedServerId) &&
            servers.isNotEmpty) {
          selectedServerId = servers.first.id;
        }
      } else {
        sub.lastError = report.httpStatus != 200 && report.httpStatus != 0
            ? 'کد وضعیت سرور: ${report.httpStatus}'
            : 'هیچ سروری در پاسخ یافت نشد';
      }

      if (bestFetch != null) {
        final fallbackHeader = bestFetch.headers['fallback-url'] ??
            bestFetch.headers['x-fallback-url'];
        if (fallbackHeader != null && fallbackHeader.startsWith('http')) {
          sub.fallbackUrl = fallbackHeader.trim();
        }

        final info = bestFetch.headers['subscription-userinfo'];
        if (info != null) {
          sub.usedBytes = 0;
          for (final part in info.split(';')) {
            final kv = part.trim().split('=');
            if (kv.length != 2) continue;
            final value = double.tryParse(kv[1].trim())?.toInt() ?? 0;
            switch (kv[0].trim().toLowerCase()) {
              case 'upload':
              case 'download':
                sub.usedBytes += value;
                break;
              case 'total':
                sub.totalBytes = value;
                break;
              case 'expire':
                sub.expireSec = value;
                break;
            }
          }
        }
        final title = bestFetch.headers['profile-title'];
        if (title != null && title.isNotEmpty && sub.autoName) {
          var t = title.trim();
          if (t.toLowerCase().startsWith('base64:')) {
            t = LinkParser.decodeBase64Loose(t.substring(7)) ?? t;
          }
          if (t.isNotEmpty) {
            sub.name = t;
            for (final s in servers.where((s) => s.subId == sub.id)) {
              s.subName = t;
            }
          }
        }
      }

      sub.isUpdating = false;
      if (report.added > 0) {
        sub.serverCount = report.added;
        sub.updatedAt = DateTime.now().millisecondsSinceEpoch;
      }
      rebuild();
      await persist();

      if (silent) return;
      if (report.hasProblems) {
        lastImportReport = (sub.name, report);
        rebuild();
      } else {
        showSnack(
            'اشتراک «${sub.name}» بروزرسانی شد (${report.added} سرور) ✅');
      }
    } catch (e) {
      sub.isUpdating = false;
      sub.lastError = e.toString();
      rebuild();
      if (!silent) showSnack('خطا در آپدیت «${sub.name}»: $e');
    }
  }

  Future<void> updateAllSubscriptions() async {
    if (subscriptions.isEmpty) {
      showSnack('هیچ سابسکریپشنی ثبت نشده است!');
      return;
    }
    for (final sub in List<SubscriptionItem>.from(subscriptions)) {
      await updateSubscription(sub);
    }
  }

  /// آپدیت خودکار: هر اشتراک بر اساس بازه‌ی خودش.
  Future<void> autoUpdateOldSubscriptions() async {
    if (!autoUpdateSubs) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final sub in List<SubscriptionItem>.from(subscriptions)) {
      final cutoff = now - sub.updateIntervalHours * 3600 * 1000;
      if (sub.updatedAt <= cutoff) {
        await updateSubscription(sub, silent: true);
      }
    }
    checkTrafficAlerts();
  }

  /// هشدار حجم اشتراک (بدون تایمر؛ فقط بعد از آپدیت اشتراک‌ها اجرا می‌شود).
  void checkTrafficAlerts() {
    for (final sub in subscriptions) {
      if (sub.totalBytes <= 0) continue;
      final ratio = sub.usedBytes / sub.totalBytes;
      if (ratio >= 0.8) {
        if (_alertedSubs.add(sub.id)) {
          addInboxMessage(
            'حجم اشتراک رو به اتمام',
            '${sub.name}: بیش از ۸۰٪ حجم مصرف شده است.',
          );
        }
      } else {
        _alertedSubs.remove(sub.id);
      }
    }
  }
}
