import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/data/account.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/screens/management_screen.dart';
import 'package:libya_health/screens/payment_screen.dart';
import 'package:libya_health/widgets/announcement_carousel.dart';

const sampleAnnouncements = <Map<String, dynamic>>[
  {
    'id': 1,
    'title': 'استقبال طبيب زائر',
    'body': 'تفاصيل توضيحية لاختبار التصميم فقط',
    'kind': 'visiting_doctor',
    'facility_name': 'مصحة البصر',
    'ends_on': '2026-11-01',
  },
  {
    'id': 2,
    'title': 'تحديث جدول العيادات',
    'body': 'نص الإعلان الثاني',
    'kind': 'schedule_change',
    'facility_name': 'مستشفى الحكمة',
    'ends_on': '2026-11-02',
  },
];
void main() {
  test('LYD amounts retain millimes and time input is validated', () {
    expect(parseFee('25.500'), 25500);
    expect(lydAmount(25500), '25.500 د.ل');
    expect(parseMinutes('09:30'), 570);
    expect(() => parseMinutes('25:00'), throwsFormatException);
    expect(() => parseFee('1.0001'), throwsFormatException);
  });
  testWidgets('banner swipes in RTL, opens details, and fits small width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                disableAnimations: true,
                size: Size(320, 720),
              ),
              child: const AnnouncementCarousel(
                previewItems: sampleAnnouncements,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('استقبال طبيب زائر'));
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل توضيحية لاختبار التصميم فقط'), findsOneWidget);
    Navigator.of(tester.element(find.text('تفاصيل توضيحية لاختبار التصميم فقط'))).pop();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(280, 0));
    await tester.pumpAndSettle();
    expect(find.text('تحديث جدول العيادات'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
  testWidgets(
    'payment screen shows institution account and never enables online card capture',
    (tester) async {
      final previous = AuthController.instance;
      AuthController.instance = AuthController(
        useStorage: false,
        transport: (method, path, body, token) async => {
          'bank': {
            'name': 'المرفق التجريبي',
            'bank_name': 'مصرف اختبار',
            'bank_account_name': 'حساب اختبار',
            'bank_account_number': 'TEST-ACCOUNT',
            'bank_iban': null,
          },
          'bank_ready': true,
          'fee_minor': 25500,
          'payment_status': 'unpaid',
          'online_ready': false,
        },
      );
      addTearDown(() => AuthController.instance = previous);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const LibyaHealthApp(initialScreen: PaymentScreen(bookingId: 1)),
      );
      await tester.pumpAndSettle();
      expect(find.text('الحساب المصرفي للمرفق'), findsOneWidget);
      expect(find.text('TEST-ACCOUNT'), findsOneWidget);
      expect(find.text('رقم البطاقة'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('manager sees only assigned facility and bookings for review', (
    tester,
  ) async {
    final previous = AuthController.instance;
    final auth = AuthController(
      useStorage: false,
      transport: (method, path, body, token) async {
        if (Uri.parse(path).path == '/manage/facilities') {
          return [
            {'id': 1001, 'name': 'مصحة البصر'},
          ];
        }
        if (Uri.parse(path).path.endsWith('/bookings')) {
          return {'total': 1, 'items': [
            {
              'id': 5,
              'doctor_name': 'طبيب اختبار',
              'user_name': 'مستخدم اختبار',
              'contact_phone': '0900000000',
              'requested_date': '2026-11-01',
              'arrival_time': '10:30',
              'queue_number': 7,
              'status': 'pending',
            },
          ]};
        }
        return [];
      },
    )..user = const AppUser(2, 'مسؤول اختبار', '0900000000', roleId: 2);
    AuthController.instance = auth;
    addTearDown(() {
      AuthController.instance = previous;
      auth.dispose();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LibyaHealthApp(initialScreen: ManagementScreen()),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('تثبيت الموعد'), 250, scrollable: find.byType(Scrollable).last);
    expect(find.text('تثبيت الموعد'), findsOneWidget);
    expect(find.text('رقم الطابور: 7'), findsOneWidget);
    expect(find.byTooltip('إدارة النظام'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
