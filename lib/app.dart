import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';

import 'controller/instance.dart';
import 'core/constants.dart';
import 'ui/biometric_gate.dart';
import 'ui/home/home_page.dart';
import 'ui/theme.dart';

class ShinVPNApp extends StatelessWidget {
  const ShinVPNApp({super.key});

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        return ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            // accent: از پالت کاربر یا (در حالت Material You) از والپیپر سیستم
            final userAccent =
                Color(kAccentChoices[controller.accentIndex].$2);
            final amoled =
                controller.themeMode == AppThemeModeSetting.amoled;
            final lightAccent =
                controller.useMaterialYou && lightDynamic != null
                    ? lightDynamic.primary
                    : userAccent;
            final darkAccent =
                controller.useMaterialYou && darkDynamic != null
                    ? darkDynamic.primary
                    : userAccent;

            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'SHIN',
              theme: buildAppTheme(Brightness.light, accent: lightAccent),
              darkTheme: buildAppTheme(Brightness.dark,
                  accent: darkAccent, amoled: amoled),
              themeMode: switch (controller.themeMode) {
                AppThemeModeSetting.system => ThemeMode.system,
                AppThemeModeSetting.dark => ThemeMode.dark,
                AppThemeModeSetting.light => ThemeMode.light,
                AppThemeModeSetting.amoled => ThemeMode.dark,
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
              home: const BiometricGate(child: HomePage()),
            );
          },
        );
      },
    );
  }
}
