import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'pin_lock_controller.dart';
import 'pin_lock_overlay.dart';

/// غلاف عام فوق جذر التطبيق (بما يشمل النوافذ المنبثقة Dialogs والقوائم)
/// يرصد حركة الماوس، النقر، التمرير، وضغطات لوحة المفاتيح لتصفير مؤقت الخمول،
/// ويعرض شاشة القفل فوق كل النوافذ المفتوحة عند انتهاء مهلة الخمول.
class PinLockScope extends ConsumerStatefulWidget {
  final Widget child;

  const PinLockScope({super.key, required this.child});

  @override
  ConsumerState<PinLockScope> createState() => _PinLockScopeState();
}

class _PinLockScopeState extends ConsumerState<PinLockScope> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  void _recordActivity() {
    if (!mounted) return;
    if (!ref.read(pinSessionActiveProvider)) return;
    ref.read(pinLockProvider.notifier).resetInactivityTimer();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      _recordActivity();
    }
    // يُرجع false دائماً كي تصل ضغطات الكيبورد لحقول النص والاختصارات بشكل طبيعي
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isSessionActive = ref.watch(pinSessionActiveProvider);
    final isLocked = ref.watch(pinLockProvider.select((s) => s.isLocked));

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _recordActivity(),
      onPointerMove: (_) => _recordActivity(),
      onPointerHover: (_) => _recordActivity(),
      onPointerSignal: (_) => _recordActivity(),
      child: Stack(
        children: [
          widget.child,
          if (isSessionActive && isLocked) ...[
            const Positioned.fill(
              child: ModalBarrier(
                dismissible: false,
                color: Colors.transparent,
              ),
            ),
            const Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: FocusScope(
                  autofocus: true,
                  child: PinLockOverlay(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
