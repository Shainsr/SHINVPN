import 'package:flutter/material.dart';

import 'controller/instance.dart';
import 'core/constants.dart';
import 'ui/home/home_page.dart';
import 'ui/theme.dart';

class ShinVPNApp extends StatelessWidget {
  const ShinVPNApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'SHIN',
          theme: buildAppTheme(Brightness.light),
          darkTheme: buildAppTheme(Brightness.dark),
          themeMode: switch (controller.themeMode) {
            AppThemeModeSetting.system => ThemeMode.system,
            AppThemeModeSetting.dark => ThemeMode.dark,
            AppThemeModeSetting.light => ThemeMode.light,
          },
          scaffoldMessengerKey: homeMessengerKey,
          builder: (context, child) {
            Widget result = Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
            // سطح اندازهٔ رابط: مقیاس متن — جایگزین سبک برای هک سنگین
            // Transform.scale نسخهٔ قبل که کل صفحه را رستر می‌کرد.
            final f = kUiScaleFactors[controller.uiSizeLevel];
            if (f != 1.0) {
              final mq = MediaQuery.of(context);
              result = MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(f)),
                child: result,
              );
            }
            return result;
          },
          home: const HomePage(),
        );
      },
    );
  }
}
