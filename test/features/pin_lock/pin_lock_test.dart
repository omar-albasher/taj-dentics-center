import 'dart:ui';

import 'package:admin_dashboard/features/pin_lock/data/pin_repository.dart';
import 'package:admin_dashboard/features/pin_lock/presentation/pin_lock_controller.dart';
import 'package:admin_dashboard/features/pin_lock/presentation/pin_lock_overlay.dart';
import 'package:admin_dashboard/features/pin_lock/presentation/pin_lock_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePinRepository implements PinRepository {
  bool configured;
  String validPin;

  _FakePinRepository({this.configured = true, this.validPin = '123456'});

  @override
  Future<bool> hasPin() async => configured;

  @override
  Future<bool> verifyPin(String pin) async => pin == validPin;

  @override
  Future<void> setPin(String pin) async {
    configured = true;
    validPin = pin;
  }
}

Widget _buildTestApp({
  required _FakePinRepository repo,
  required Duration timeout,
  bool sessionActive = true,
  VoidCallback? onDialogActionPressed,
}) {
  return ProviderScope(
    overrides: [
      pinRepositoryProvider.overrideWithValue(repo),
      pinInactivityDurationProvider.overrideWithValue(timeout),
      pinSessionActiveProvider.overrideWithValue(sessionActive),
    ],
    child: MaterialApp(
      builder: (_, child) => PinLockScope(
        child: child ?? const SizedBox.shrink(),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('إضافة متدرب جديد'),
                      content: const TextField(
                        key: Key('dialog_text_field'),
                      ),
                      actions: [
                        TextButton(
                          onPressed: onDialogActionPressed ?? () {},
                          child: const Text('حفظ النموذج'),
                        ),
                      ],
                    ),
                  );
                },
                child: const Text('فتح النموذج'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('PinLock default timeout & session guard', () {
    test('defaults inactivity duration to 5 minutes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(pinInactivityDurationProvider),
        const Duration(minutes: 5),
      );
    });

    test('does not lock when session is inactive even after timeout', () async {
      final container = ProviderContainer(
        overrides: [
          pinRepositoryProvider.overrideWithValue(_FakePinRepository()),
          pinInactivityDurationProvider
              .overrideWithValue(const Duration(milliseconds: 60)),
          pinSessionActiveProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      container.read(pinLockProvider);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(container.read(pinLockProvider).isLocked, isFalse);
    });
  });

  group('PinLockScope activity tracking & overlay ordering', () {
    testWidgets(
        'keyboard typing inside an open dialog resets timer and prevents premature lock',
        (tester) async {
      final repo = _FakePinRepository(configured: true);
      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          timeout: const Duration(seconds: 2),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('فتح النموذج'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dialog_text_field')));
      await tester.pump();

      // Simulate periodic typing across 4 intervals totaling 2.8s > 2s timeout.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 700));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
      }

      // Should still be unlocked because typing kept resetting the timer.
      expect(find.byType(PinLockOverlay), findsNothing);
      expect(find.text('إضافة متدرب جديد'), findsOneWidget);
    });

    testWidgets(
        'pointer movement inside an open dialog resets timer and prevents premature lock',
        (tester) async {
      final repo = _FakePinRepository(configured: true);
      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          timeout: const Duration(seconds: 2),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('فتح النموذج'));
      await tester.pumpAndSettle();

      final dialogCenter = tester.getCenter(find.text('إضافة متدرب جديد'));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: dialogCenter);
      addTearDown(gesture.removePointer);

      // Move mouse across 4 intervals totaling 2.8s > 2s timeout.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 700));
        await gesture.moveTo(dialogCenter + Offset(i * 5.0 + 1, 0));
        await tester.pump();
      }

      expect(find.byType(PinLockOverlay), findsNothing);
    });

    testWidgets(
        'locks above open dialog after true inactivity, blocks dialog taps, and restores dialog on unlock',
        (tester) async {
      var dialogButtonTapped = false;
      final repo = _FakePinRepository(configured: true, validPin: '123456');

      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          timeout: const Duration(seconds: 2),
          onDialogActionPressed: () => dialogButtonTapped = true,
        ),
      );
      await tester.pump();

      await tester.tap(find.text('فتح النموذج'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('dialog_text_field')),
        'بيانات المتدرب',
      );
      await tester.pump();

      // Wait past inactivity timeout without any interaction.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.byType(PinLockOverlay), findsOneWidget);

      // ModalBarrier + overlay must sit above the dialog and block clicks.
      await tester.tap(find.text('حفظ النموذج'), warnIfMissed: false);
      await tester.pump();
      expect(dialogButtonTapped, isFalse);

      // Unlock using keypad digits 1..6.
      for (final digit in ['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.byType(PinLockOverlay), findsNothing);
      expect(find.text('إضافة متدرب جديد'), findsOneWidget);
      expect(find.text('بيانات المتدرب'), findsOneWidget);
    });

    testWidgets(
        'renders horizontal split vault on wide desktop (1280x800), stacks cleanly on 390x844, and shows error on invalid PIN',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final repo = _FakePinRepository(configured: true, validPin: '654321');
      await tester.pumpWidget(
        _buildTestApp(
          repo: repo,
          timeout: const Duration(seconds: 1),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('مركز تاج للتعويضات السنية'), findsOneWidget);
      expect(find.text('حماية الجلسة النشطة'), findsOneWidget);

      // In RTL wide layout, brand title pane sits to the right of keypad pane
      final titleRect = tester.getRect(find.text('مركز تاج للتعويضات السنية'));
      final keypadBtnRect = tester.getRect(find.text('5'));
      expect(titleRect.left, greaterThan(keypadBtnRect.right));

      // Entering wrong 6-digit PIN shows error & shakes without throwing
      for (final digit in ['1', '1', '1', '1', '1', '1']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('غير صحيح'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Narrow viewport stacks cleanly without overflow
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
