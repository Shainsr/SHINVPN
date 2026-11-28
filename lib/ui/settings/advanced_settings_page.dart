import 'package:flutter/material.dart';

import '../../controller/instance.dart';
import '../../core/constants.dart';
import '../home/home_sheets.dart';
import '../theme.dart';
import 'apps_page.dart';

/// تنظیمات پیشرفته — همهٔ تنظیمات فنی، دسته‌بندی‌شده.
class AdvancedSettingsPage extends StatelessWidget {
  const AdvancedSettingsPage({super.key});

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: kMutedText,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _settingsCard(List<Widget> children, BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(
                  height: 1,
                  indent: 56,
                  color: Theme.of(context).dividerColor),
          ],
        ],
      ),
    );
  }

  Widget _icon(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }

  Widget _switchTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      secondary: _icon(icon, Theme.of(context).colorScheme.primary),
      title: Text(title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle,
              style: const TextStyle(fontSize: 11, color: kMutedText)),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: _icon(icon, Theme.of(context).colorScheme.primary),
      title: Text(title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: kMutedText)),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: onTap,
    );
  }

  Future<void> _editPingUrl(BuildContext context) async {
    final urlCtrl = TextEditingController(text: controller.pingTestUrl);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sheetHeader(
                Icons.link_rounded, Theme.of(ctx).colorScheme.primary,
                'آدرس تست پینگ'),
            const SizedBox(height: 14),
            TextField(
              controller: urlCtrl,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(hintText: 'https://...'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('انصراف'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      final v = urlCtrl.text.trim();
                      if (v.startsWith('https://') ||
                          v.startsWith('http://')) {
                        controller
                            .updateSetting(() => controller.pingTestUrl = v);
                      }
                      Navigator.pop(ctx);
                    },
                    child: const Text('ذخیره'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final accent = Theme.of(context).colorScheme.primary;
    final hasCustomRouting =
        c.customDirectIps.isNotEmpty || c.customDirectDomains.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات پیشرفته')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // ================= اتصال و شبکه =================
            _sectionTitle('اتصال و شبکه'),
            _settingsCard([
              ListTile(
                leading: _icon(Icons.swap_horiz_rounded, accent),
                title: const Text('حالت اتصال',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    'VPN کل دستگاه را تونل می‌کند؛ فقط پروکسی برای برنامه‌های دارای تنظیم پروکسی',
                    style: TextStyle(fontSize: 11, color: kMutedText)),
                trailing: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                        value: false, label: Text('VPN')),
                    ButtonSegment(value: true, label: Text('پروکسی')),
                  ],
                  selected: {c.isProxyOnly},
                  onSelectionChanged: (v) =>
                      c.updateSetting(() => c.isProxyOnly = v.first),
                ),
              ),
              _switchTile(
                context,
                icon: Icons.wifi_find_rounded,
                title: 'اتصال خودکار به شبکه',
                subtitle:
                    'وقتی به Wi-Fi یا دیتای موبایل وصل شدید، برنامه خودکار متصل شود',
                value: c.autoConnectUnsafe,
                onChanged: (v) =>
                    c.updateSetting(() => c.autoConnectUnsafe = v),
              ),
              _switchTile(
                context,
                icon: Icons.power_settings_new_rounded,
                title: 'اتصال خودکار پس از روشن شدن گوشی',
                subtitle:
                    'برقراری اتصال VPN بلافاصله بعد از ری‌استارت دستگاه',
                value: c.autoConnectOnBoot,
                onChanged: (v) =>
                    c.updateSetting(() => c.autoConnectOnBoot = v),
              ),
              _tile(
                context,
                icon: Icons.security_rounded,
                title: 'Kill Switch (قطع اینترنت بدون VPN)',
                subtitle:
                    'Always-on و Block without VPN را در تنظیمات VPN سیستم فعال کنید',
                trailing: const Icon(Icons.open_in_new_rounded, size: 16),
                onTap: () async {
                  try {
                    await kQuickControlsChannel
                        .invokeMethod('openVpnSettings');
                  } catch (_) {
                    controller.showSnack(
                        'باز کردن تنظیمات VPN ممکن نشد — دستی از Settings اندروید باز کنید');
                  }
                },
              ),
              _switchTile(
                context,
                icon: Icons.router_rounded,
                title: 'بای‌پس شبکهٔ محلی (LAN)',
                subtitle: 'ارتباط مستقیم با مودم و دستگاه‌های داخل خانه',
                value: c.bypassLan,
                onChanged: (v) =>
                    c.updateSetting(() => c.bypassLan = v, reconnect: true),
              ),
            ], context),

            // ================= مسیریابی و فیلتر =================
            _sectionTitle('مسیریابی و فیلتر'),
            _settingsCard([
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'روتینگ ایران (دامنه‌های .ir و رنج‌های ایران)',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Icon(Icons.check_circle_rounded,
                        color: kSuccessGreen, size: 18),
                    SizedBox(width: 6),
                    Text('همیشه فعال',
                        style:
                            TextStyle(fontSize: 11, color: kMutedText)),
                  ],
                ),
              ),
              _tile(
                context,
                icon: Icons.apps_rounded,
                title: 'برنامه‌های خارج از VPN (Split Tunneling)',
                subtitle: '${c.bypassApps.length} برنامه مستقیم وصل می‌شوند',
                onTap: () => openAppsPage(context),
              ),
              _tile(
                context,
                icon: Icons.alt_route_rounded,
                title: 'قوانین روتینگ سفارشی (Happ / لیست IP)',
                subtitle: hasCustomRouting
                    ? '${c.customDirectIps.length} رنج IP • ${c.customDirectDomains.length} دامنه'
                    : 'چسباندن متن happ://routing/add/... یا لیست IP',
                onTap: () => showCustomRoutingSheet(context),
              ),
              _switchTile(
                context,
                icon: Icons.block_rounded,
                title: 'مسدودساز تبلیغات و ردیاب‌ها (AdBlock)',
                subtitle: 'حذف تبلیغات درون‌برنامه‌ای و سایت‌ها با هسته Xray',
                value: c.enableAdBlock,
                onChanged: (v) =>
                    c.updateSetting(() => c.enableAdBlock = v, reconnect: true),
              ),
              ListTile(
                leading: _icon(Icons.dns_rounded, accent),
                title: const Text('سرور DNS ترجیحی',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final d in kDnsOptions)
                        ChoiceChip(
                          label: Text(
                            d == '94.140.14.14'
                                ? 'AdGuard'
                                : d == '1.1.1.1'
                                    ? 'Cloudflare'
                                    : d == '8.8.8.8'
                                        ? 'Google'
                                        : d,
                            style: const TextStyle(fontSize: 11),
                          ),
                          selected: c.selectedDns == d,
                          onSelected: (_) => c.updateSetting(
                            () => c.selectedDns = d,
                            reconnect: true,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ], context),

            // ================= ضد فیلترینگ و پایداری =================
            _sectionTitle('ضد فیلترینگ و پایداری'),
            _settingsCard([
              _switchTile(
                context,
                icon: Icons.auto_fix_high_rounded,
                title: 'دور زدن محدودیت اپراتورها (TLS Fragment)',
                subtitle: 'تکه‌تکه کردن پکت‌های TLS برای همراه اول و ایرانسل',
                value: c.enableTlsFragment,
                onChanged: (v) => c.updateSetting(
                  () => c.enableTlsFragment = v,
                  reconnect: true,
                ),
              ),
              if (c.enableTlsFragment)
                ListTile(
                  leading: _icon(Icons.segment_rounded, accent),
                  title: const Text('الگوی Fragment',
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: 'tlshello', label: Text('TLS Hello')),
                      ButtonSegment(value: '1-3', label: Text('قوی (1-3)')),
                    ],
                    selected: {c.fragmentPackets},
                    onSelectionChanged: (v) => c.updateSetting(() {
                      c.fragmentPackets = v.first;
                      if (v.first == '1-3') {
                        c.fragmentLength = '5-10';
                        c.fragmentInterval = '5-10';
                      } else {
                        c.fragmentLength = '10-20';
                        c.fragmentInterval = '10-20';
                      }
                    }, reconnect: true),
                  ),
                ),
              _switchTile(
                context,
                icon: Icons.alt_route_rounded,
                title: 'تجمیع اتصال (Mux)',
                subtitle:
                    'ارسال چند درخواست روی یک اتصال (برای Reality خاموش باشد)',
                value: c.enableMux,
                onChanged: (v) =>
                    c.updateSetting(() => c.enableMux = v, reconnect: true),
              ),
              _switchTile(
                context,
                icon: Icons.shield_outlined,
                title: 'پذیرش TLS نامعتبر',
                subtitle: 'گواهی‌های ناامن یا خودامضا را بپذیر',
                value: c.allowInsecure,
                onChanged: (v) =>
                    c.updateSetting(() => c.allowInsecure = v, reconnect: true),
              ),
              _switchTile(
                context,
                icon: Icons.language_rounded,
                title: 'پشتیبانی از IPv6',
                subtitle: 'فقط در صورت پشتیبانی اپراتور یا اینترنت شما',
                value: c.enableIPv6,
                onChanged: (v) =>
                    c.updateSetting(() => c.enableIPv6 = v, reconnect: true),
              ),
              _switchTile(
                context,
                icon: Icons.swap_horiz_rounded,
                title: 'پایش سلامت اتصال',
                subtitle:
                    'تشخیص افت کیفیت و پیشنهاد سرور جایگزین؛ تغییر سرور فقط با تأیید شما',
                value: c.healthMonitor,
                onChanged: (v) => c.updateSetting(() => c.healthMonitor = v),
              ),
              _tile(
                context,
                icon: Icons.cell_tower_rounded,
                title: 'پروفایل آماده اپراتورها',
                subtitle: 'تنظیم خودکار Fragment و DNS با یک لمس',
                onTap: () => showCarrierPresetSheet(context),
              ),
            ], context),

            // ================= لیست سرورها و تست پینگ =================
            _sectionTitle('لیست سرورها و تست پینگ'),
            _settingsCard([
              _switchTile(
                context,
                icon: Icons.visibility_off_rounded,
                title: 'پنهان کردن سرورهای خراب',
                subtitle: 'سرورها حذف نمی‌شوند؛ فقط از لیست پنهان می‌شوند',
                value: c.hideDeadServers,
                onChanged: (v) async {
                  c.hideDeadServers = v;
                  await c.storage.setValue('x_hideDead', v);
                  c.rebuild();
                },
              ),
              ListTile(
                leading: _icon(Icons.sort_rounded, accent),
                title: const Text('مرتب‌سازی پیش‌فرض لیست',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('پیش‌فرض')),
                    ButtonSegment(value: 1, label: Text('نام')),
                    ButtonSegment(value: 2, label: Text('پینگ')),
                  ],
                  selected: {c.serverSortMode},
                  onSelectionChanged: (v) async {
                    c.serverSortMode = v.first;
                    await c.storage.setValue('x_sortMode', v.first);
                    c.rebuild();
                  },
                ),
              ),
              _switchTile(
                context,
                icon: Icons.filter_2_rounded,
                title: 'بهترین از دو پینگ (Best of Two)',
                subtitle: 'برای سرور متصل، دو نمونه گرفته و سریع‌تر ثبت می‌شود',
                value: c.pingBestOfTwo,
                onChanged: (v) => c.updateSetting(() => c.pingBestOfTwo = v),
              ),
              ListTile(
                leading: _icon(Icons.timer_outlined, accent),
                title: const Text('مهلت پینگ (Timeout)',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 5, label: Text('5s')),
                    ButtonSegment(value: 7, label: Text('7s')),
                    ButtonSegment(value: 10, label: Text('10s')),
                    ButtonSegment(value: 15, label: Text('15s')),
                  ],
                  selected: {c.pingTimeoutSec},
                  onSelectionChanged: (v) =>
                      c.updateSetting(() => c.pingTimeoutSec = v.first),
                ),
              ),
              ListTile(
                leading: _icon(Icons.link_rounded, accent),
                title: const Text('آدرس تست تأخیر (Ping URL)',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  c.pingTestUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: kMutedText),
                ),
                trailing: const Icon(Icons.edit_rounded, size: 18),
                onTap: () => _editPingUrl(context),
              ),
            ], context),

            // ================= پاکسازی =================
            _sectionTitle('پاکسازی'),
            _settingsCard([
              _tile(
                context,
                icon: Icons.delete_sweep_rounded,
                title: 'حذف همه سرورها و بازنشانی کامل',
                subtitle: 'حذف تمامی سرورها، اشتراک‌ها و ریست به حالت اول',
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('پاکسازی کامل داده‌ها'),
                      content: const Text(
                          'آیا مطمئن هستید؟ همه سرورها و تنظیمات حذف خواهند شد.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('انصراف')),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('حذف همه'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await controller.resetEverything();
                  }
                },
              ),
            ], context),
          ],
        ),
      ),
    );
  }
}
