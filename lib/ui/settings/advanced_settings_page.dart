import 'package:flutter/material.dart';

import '../../controller/instance.dart';
import '../home/home_sheets.dart';
import '../theme.dart';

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

  Future<void> _editPingUrl(BuildContext context) async {
    final controller2 = TextEditingController(text: controller.pingTestUrl);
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
              controller: controller2,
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
                      final v = controller2.text.trim();
                      if (v.startsWith('https://') ||
                          v.startsWith('http://')) {
                        controller.updateSetting(() => controller.pingTestUrl = v);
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

    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات فوق پیشرفته')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _sectionTitle('ضد فیلترینگ و پایداری اتصال'),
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
                      ButtonSegment(value: 'tlshello', label: Text('TLS Hello')),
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
                icon: Icons.swap_horiz_rounded,
                title: 'پایش سلامت اتصال',
                subtitle:
                    'تشخیص افت کیفیت و پیشنهاد سرور جایگزین؛ تغییر سرور فقط با تأیید شما',
                value: c.healthMonitor,
                onChanged: (v) => c.updateSetting(() => c.healthMonitor = v),
              ),
            ], context),
            _sectionTitle('تنظیمات هسته Xray'),
            _settingsCard([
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
            ], context),
            _sectionTitle('تنظیمات و متد تست پینگ'),
            _settingsCard([
              _switchTile(
                context,
                icon: Icons.timeline_rounded,
                title: 'اعمال مسیریابی روی پینگ',
                subtitle: 'قوانین بای‌پس ایران و LAN در محاسبهٔ پینگ لحاظ شوند',
                value: c.pingBypassRouting,
                onChanged: (v) =>
                    c.updateSetting(() => c.pingBypassRouting = v),
              ),
              _switchTile(
                context,
                icon: Icons.filter_2_rounded,
                title: 'بهترین از دو پینگ (Best of Two)',
                subtitle: 'دو پینگ مجزا ارسال و نتیجه سریع‌تر ثبت می‌شود',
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
          ],
        ),
      ),
    );
  }
}
