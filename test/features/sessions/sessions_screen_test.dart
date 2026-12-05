import 'package:admin_dashboard/features/sessions/data/admin_sessions_repository.dart';
import 'package:admin_dashboard/features/sessions/domain/session_model.dart';
import 'package:admin_dashboard/features/sessions/presentation/sessions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeAdminSessionsRepository implements AdminSessionsRepository {
  final List<String> closedIds = [];
  String _status = 'open';

  @override
  Future<List<AdminSessionModel>> getSessions() async {
    return [
      AdminSessionModel(
        id: 's1',
        cohortId: 'c1',
        cohortName: 'A1',
        courseName: 'برمجة مبتدئ',
        sessionNumber: 1,
        scheduledAt: DateTime(2026, 12, 3, 12, 1),
        status: _status,
        qrToken: 'qr-1',
        openedAt: DateTime(2026, 12, 3, 12, 2),
        title: 'OOP',
        durationMinutes: 60,
      ),
    ];
  }

  @override
  Future<void> closeSession(String sessionId) async {
    closedIds.add(sessionId);
    _status = 'closed';
  }

  @override
  Future<Map<String, dynamic>?> getLatestCronLog() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
      'closing a session inside ShellRoute dismisses dialog only and invokes closeSession',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeRepo = _FakeAdminSessionsRepository();
    final router = GoRouter(
      initialLocation: '/sessions',
      routes: [
        ShellRoute(
          builder: (_, __, child) => Scaffold(body: child),
          routes: [
            GoRoute(
              path: '/sessions',
              builder: (_, __) => const SessionsScreen(),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminSessionsRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('إغلاق الجلسة'), findsOneWidget);

    // Open confirmation dialog
    await tester.tap(find.text('إغلاق الجلسة'));
    await tester.pumpAndSettle();
    expect(
      find.text(
          'هل أنت متأكد من إغلاق الجلسة؟ لن يتمكن المتدربون من تسجيل حضورهم بعد الإغلاق.'),
      findsOneWidget,
    );

    // Confirm close inside dialog
    await tester.tap(find.widgetWithText(ElevatedButton, 'إغلاق'));
    await tester.pumpAndSettle();

    expect(fakeRepo.closedIds, ['s1']);
    // Page must remain mounted (not popped to a blank/white route)
    expect(find.text('الجلسات'), findsOneWidget);
    expect(find.text('تم إغلاق الجلسة بنجاح ✓'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
