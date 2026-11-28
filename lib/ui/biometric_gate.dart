import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../controller/instance.dart';
import '../ui/theme.dart';

/// دروازهٔ قفل بیومتریک — وقتی فعال باشد، ورود به برنامه نیازمند تأیید
/// اثر انگشت/چهره یا PIN دستگاه است؛ بعد از ۳۰ ثانیه در پس‌زمینه هم قفل می‌شود.
class BiometricGate extends StatefulWidget {
  final Widget child;

  const BiometricGate({super.key, required this.child});

  @override
  State<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<BiometricGate>
    with WidgetsBindingObserver {
  bool _unlocked = false;
  bool _authenticating = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _unlocked = !controller.lockWithBiometric;
    if (!_unlocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      if (controller.lockWithBiometric &&
          pausedAt != null &&
          DateTime.now().difference(pausedAt).inSeconds > 30) {
        _pausedAt = null;
        if (mounted) {
          setState(() => _unlocked = false);
          _authenticate();
        }
      }
    }
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    _authenticating = true;
    if (mounted) setState(() {});
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'برای ورود به SHIN، هویت خود را تأیید کنید',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // اجازهٔ PIN دستگاه هم داده شود
        ),
      );
      if (mounted) setState(() => _unlocked = ok);
    } catch (_) {
      if (mounted) setState(() {}); // کاربر با دکمهٔ دستی دوباره امتحان می‌کند
    } finally {
      _authenticating = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!controller.lockWithBiometric || _unlocked) {
      return widget.child;
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.lockWithBiometric) {
          return widget.child;
        }
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.12),
                  ),
                  child: Icon(Icons.fingerprint_rounded,
                      size: 52,
                      color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 20),
                const Text(
                  'SHIN قفل است',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'برای ورود، هویت خود را تأیید کنید',
                  style: TextStyle(fontSize: 13, color: kMutedText),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed:
                      _authenticating ? null : () => _authenticate(),
                  icon: _authenticating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.lock_open_rounded),
                  label:
                      Text(_authenticating ? 'در انتظار تأیید…' : 'رفع قفل'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
