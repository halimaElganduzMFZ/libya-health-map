import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/data/account.dart';
import 'package:libya_health/data/directory.dart';
import 'package:libya_health/data/al_basar_schedule.dart';
import 'package:libya_health/screens/advanced_search_screen.dart';
import 'package:libya_health/screens/app_shell.dart';
import 'package:libya_health/widgets/doctor_card.dart';
import 'package:libya_health/data/doctor_schedule.dart';
import 'package:libya_health/screens/appointment_form_screen.dart';

void main() {
  late AuthController previous, auth;
  late Set<int> saved;
  late List<String> calls;
  Map<String, dynamic>? booking;
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('ly.libyahealth/reminders'),
          (call) async => call.method == 'permission'
              ? false
              : call.method == 'list'
              ? <String>[]
              : null,
        );
    previous = AuthController.instance;
    saved = {};
    calls = [];
    booking = null;
    DirectoryRepository.favoriteIds.clear();
    auth = AuthController(
      useStorage: false,
      transport: (method, path, body, token) async {
        calls.add('$method $path');
        if (path == '/auth/login' || path == '/auth/register') {
          return {
            'token': List.filled(64, 'a').join(),
            'user': {
              'id': 1,
              'full_name': 'مستخدم الواجهة',
              'phone': '+218912345678',
            },
          };
        }
        if (token == null) throw const AccountException('login_required');
        if (path == '/me/favorites') return saved.toList();
        if (path.startsWith('/me/favorites/')) {
          final id = int.parse(path.split('/').last);
          method == 'PUT' ? saved.add(id) : saved.remove(id);
          return {'saved': method == 'PUT'};
        }
        if (path == '/me/appointments' && method == 'POST') {
          booking = body;
          return {'id': 88, 'status': 'pending'};
        }
        if (path == '/me/appointments') return [];
        if (path == '/auth/logout') return {'logged_out': true};
        throw const AccountException('not_found');
      },
    );
    AuthController.instance = auth;
  });
  tearDown(() {
    AuthController.instance = previous;
    DirectoryRepository.favoriteIds.clear();
    auth.dispose();
  });
  Future<void> phoneSize(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> login(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('auth-phone')),
      '0912345678',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'PreviewOnly123',
    );
    await tester.ensureVisible(find.text('دخول ومتابعة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('دخول ومتابعة'));
    await tester.pumpAndSettle();
  }

  test(
    'phone normalization accepts Arabic digits and refuses invalid numbers',
    () {
      expect(normalizePhone('٠٩١ ٢٣٤ ٥٦٧٨'), '+218912345678');
      expect(normalizePhone('00218 91-2345678'), '+218912345678');
      expect(validPhone('12345'), isFalse);
    },
  );
  test('logout clears both account and favorites', () async {
    await auth.authenticate(phone: '0912345678', password: 'PreviewOnly123');
    await auth.toggleFavorite(1001);
    expect(auth.favoriteIds, contains(1001));
    await auth.logout();
    expect(auth.user, isNull);
    expect(auth.token, isNull);
    expect(auth.favoriteIds, isEmpty);
  });
  testWidgets(
    'guest favorite prompts login and resumes exact favorite action',
    (tester) async {
      await phoneSize(tester);
      await tester.pumpWidget(
        const LibyaHealthApp(
          initialScreen: AdvancedSearchScreen(initialQuery: 'بنغازي'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('حفظ المرفق'));
      await tester.pumpAndSettle();
      expect(find.text('حسابك في Libya Health'), findsOneWidget);
      expect(auth.favoriteIds, isEmpty);
      expect(calls.where((c) => c.startsWith('PUT')), isEmpty);
      await login(tester);
      expect(find.text('البحث المتقدم'), findsOneWidget);
      expect(auth.favoriteIds, contains(1004));
      expect(calls.where((c) => c == 'PUT /me/favorites/1004').length, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('cancelled login preserves guest browsing and never saves', (
    tester,
  ) async {
    await phoneSize(tester);
    await tester.pumpWidget(
      const LibyaHealthApp(
        initialScreen: AdvancedSearchScreen(initialQuery: 'بنغازي'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('حفظ المرفق'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('متابعة التصفح كزائر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('متابعة التصفح كزائر'));
    await tester.pumpAndSettle();
    expect(auth.favoriteIds, isEmpty);
    expect(auth.signedIn, isFalse);
    expect(find.text(hakimFacility.name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'booking requires login and preserves selected doctor through form submission',
    (tester) async {
      await phoneSize(tester);
      final day=DateTime.now().add(const Duration(days:2));
      final shift = alBasarSchedule(day).firstWhere((s)=>sameDay(s.date,day));
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: DoctorAppointmentCard(
              shift: shift,
              facility: alBasarFacility,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض تفاصيل الطبيب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('طلب موعد'));
      await tester.pumpAndSettle();
      expect(booking, isNull);
      await login(tester);
      expect(find.text('خطوة أقرب إلى زيارتك'), findsOneWidget);
      expect(find.text(shift.name), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        '+218912345678',
      );
      await tester.scrollUntilVisible(
        find.text('أفهم أن الموعد يحتاج تأكيد المرفق'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('حفظ طلب الموعد'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ طلب الموعد'));
      await tester.pumpAndSettle();
      expect(find.text('حُفظ طلبك'), findsOneWidget);
      expect(booking!['doctor_name'], shift.name);
      expect(booking!['facility_id'], 1001);
      expect(booking!['contact_phone'], '+218912345678');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'bottom navigation shows five destinations and protects member tabs',
    (tester) async {
      await phoneSize(tester);
      await tester.pumpWidget(const LibyaHealthApp(initialScreen: AppShell()));
      await tester.pumpAndSettle();
      for (final label in [
        'الرئيسية',
        'البحث',
        'المفضلة',
        'مواعيدي',
        'حسابي',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('مواعيدي'));
      await tester.pumpAndSettle();
      expect(find.text('حسابك في Libya Health'), findsOneWidget);
      expect(calls, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  for (final hour in [9, 15]) {
    testWidgets(
      'Wednesday booking at $hour keeps selected day and validates elapsed time',
      (tester) async {
        await phoneSize(tester);
        await auth.authenticate(
          phone: '0912345678',
          password: 'PreviewOnly123',
        );
        final shift = DoctorShift(
          name: 'د. أحمد سويسي',
          specialty: 'العيون',
          date: DateTime(2026, 10, 21),
          period: ShiftPeriod.morning,
          startMinutes: hour * 60 + 30,
        );
        await tester.pumpWidget(
          LibyaHealthApp(
            initialScreen: AppointmentFormScreen(
              facility: alBasarFacility,
              shift: shift,
              now: () => DateTime(2026, 10, 21, 12),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('21 أكتوبر 2026'));
        expect(find.text('21 أكتوبر 2026'), findsOneWidget);
        expect(find.text('22 أكتوبر 2026'), findsNothing);
        await tester.scrollUntilVisible(
          find.byType(CheckboxListTile),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byType(CheckboxListTile));
        await tester.ensureVisible(find.text('حفظ طلب الموعد'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('حفظ طلب الموعد'));
        await tester.pumpAndSettle();
        if (hour < 12) {
          expect(booking, isNull);
          expect(
            find.textContaining('ساعة الحضور المختارة مضت اليوم'),
            findsOneWidget,
          );
          await tester.ensureVisible(find.text('21 أكتوبر 2026'));
          expect(find.text('21 أكتوبر 2026'), findsOneWidget);
        } else {
          expect(booking!['requested_date'], '2026-10-21');
          expect(booking!['arrival_time'], '15:30');
          expect(find.text('حُفظ طلبك'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
