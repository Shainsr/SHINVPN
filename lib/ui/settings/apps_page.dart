import 'package:flutter/material.dart';

import '../../controller/app_controller.dart';
import '../../controller/instance.dart';
import '../theme.dart';

/// صفحهٔ Split Tunneling: انتخاب برنامه‌هایی که مستقیم (خارج از VPN) وصل می‌شوند.
class AppsPage extends StatelessWidget {
  const AppsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // بارگذاری یک‌بارهٔ فهرست برنامه‌ها
    if (controller.installedApps.isEmpty && !controller.appsLoading) {
      controller.appsLoading = true;
      controller.loadInstalledApps();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('برنامه‌های خارج از VPN'),
        actions: [
          TextButton(
            onPressed: () {
              controller.autoPickIranianApps(force: true);
            },
            child: const Text('ایرانی‌ها'),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final q = controller.appsQuery.toLowerCase();
          final shown = controller.installedApps
              .where((a) =>
                  q.isEmpty ||
                  a['name']!.toLowerCase().contains(q) ||
                  a['package']!.contains(q))
              .toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  onChanged: (v) => controller.setAppsQuery(v),
                  decoration: const InputDecoration(
                    hintText: 'جستجوی برنامه',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'برنامه‌های انتخاب‌شده مستقیم و بدون VPN وصل می‌شوند.',
                  style: TextStyle(
                      fontSize: 12, color: kMutedText, height: 1.6),
                ),
              ),
              Expanded(
                child: controller.appsLoading && controller.installedApps.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (_, i) {
                          final app = shown[i];
                          final pkg = app['package']!;
                          return CheckboxListTile(
                            value: controller.bypassApps.contains(pkg),
                            title: Text(app['name']!),
                            subtitle: Text(
                              pkg,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(fontSize: 11),
                            ),
                            onChanged: (v) =>
                                controller.toggleBypassApp(pkg, v == true),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

void openAppsPage(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppsPage()));
}
