import 'package:flutter/material.dart';

import '../../controller/instance.dart';
import 'theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;

  static const List<(IconData, String, String)> _pages = [
    (
      Icons.shield_rounded,
      'به SHIN خوش آمدید',
      'اتصال امن و سریع با یک لمس روی دکمهٔ اصلی.'
    ),
    (
      Icons.add_link_rounded,
      'سرور اضافه کنید',
      'لینک سرور یا اشتراک را از کلیپ‌بورد یا با اسکن QR Code وارد کنید.'
    ),
    (
      Icons.speed_rounded,
      'بهترین سرور را پیدا کنید',
      'هر زمان خواستید پینگ سرورها را تست کنید یا با یک لمس به سریع‌ترین سرور وصل شوید.'
    ),
  ];

  Future<void> _finish() async {
    await controller.storage.setValue('onboarding_done', true);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('رد کردن'),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    for (final page in _pages)
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: kAccent.withValues(alpha: 0.12),
                            ),
                            child: Icon(page.$1, size: 52, color: kAccent),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            page.$2,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            page.$3,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: kMutedText,
                              height: 1.7,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 20 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? kAccent
                            : kMutedText.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: last
                      ? _finish
                      : () => _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          ),
                  child: Text(last ? 'شروع' : 'بعدی'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
