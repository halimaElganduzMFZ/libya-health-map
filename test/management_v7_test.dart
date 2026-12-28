import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/data/account.dart';
import 'package:libya_health/screens/management_screen.dart';
import 'package:libya_health/widgets/management_calendar.dart';
import 'package:libya_health/widgets/management_workspace.dart';
import 'package:libya_health/widgets/shift_editor.dart';

const doctorRows = <Map<String, dynamic>>[
  {
    'assignment_id': 51,
    'full_name': 'طبيب اختبار العيون',
    'specialty': 'العيون',
  },
  {
    'assignment_id': 52,
    'full_name': 'طبيبة اختبار الأطفال',
    'specialty': 'الأطفال',
  },
];
Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_MANAGEMENT')) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(const Color(0xFFF7F9FD), BlendMode.src);
    canvas.drawImage(image, Offset.zero, Paint());
    final picture = recorder.endRecording();
    final opaque = await picture.toImage(image.width, image.height);
    final bytes = await opaque.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('D:/LibyaHealth/design-v7')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
    opaque.dispose();
    picture.dispose();
  });
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Tajawal');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Tajawal-$weight.ttf'));
    }
    await fonts.load();
    if (const bool.fromEnvironment('CAPTURE_MANAGEMENT')) {
      final icons = FontLoader('MaterialIcons');
      icons.addFont(
        Future.value(
          ByteData.sublistView(
            await File(
              'C:/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytes(),
          ),
        ),
      );
      await icons.load();
    }
  });
  test('Arabic search handles diacritics and local phone digits', () {
    expect(
      managementMatches({'name': 'أَحمد', 'phone': '0912345678'}, 'احمد ٠٩١٢٣'),
      isTrue,
    );
    expect(managementMatches({'name': 'أحمد'}, 'علي'), isFalse);
  });
  testWidgets(
    'switching management sections never reuses a differently shaped response',
    (tester) async {
      final preview = GlobalKey();
      final previous = AuthController.instance;
      final auth = AuthController(
        useStorage: false,
        transport: (method, path, body, token) async {
          final uri = Uri.parse(path);
          if (uri.path == '/manage/facilities') {
            return [
              {
                'id': 1001,
                'name': 'مرفق للاختبار',
                'address': 'عنوان للاختبار',
              },
            ];
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (uri.path.endsWith('/bookings')) return {'items': [], 'total': 0};
          return <Map<String, dynamic>>[];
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
        RepaintBoundary(
          key: preview,
          child: const LibyaHealthApp(initialScreen: ManagementScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('العيادات والفترات'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('العيادات والفترات'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('خطّط يوم العيادة'), findsOneWidget);
      expect(find.text('إضافة فترة / فتح طابور الحجز'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, preview, 'management-full');
    },
  );
  testWidgets('calendar picks the exact date and navigates month boundaries', (
    tester,
  ) async {
    DateTime? picked;
    await tester.pumpWidget(
      LibyaHealthApp(
        initialScreen: Scaffold(
          body: ManagementCalendar(
            selected: DateTime(2026, 11, 24),
            counts: const {'2026-11-25': 3},
            onSelected: (d) => picked = d,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('calendar-2026-11-25')));
    expect(picked, DateTime(2026, 11, 25));
    await tester.tap(find.byTooltip('الشهر التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('calendar-2026-12-01')));
    expect(picked, DateTime(2026, 12, 1));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'queue wizard requires doctor and explicit capacity; saves selected date and assignment',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Map<String, dynamic>? saved;
      final preview = GlobalKey();
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: RepaintBoundary(
              key: preview,
              child: ShiftEditor(
                date: DateTime(2026, 11, 25),
                doctors: doctorRows,
                save: (v) async {
                  saved = v;
                  return false;
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      expect(find.text('اختر الطبيب من القائمة أولًا.'), findsOneWidget);
      await tester.tap(find.text('طبيبة اختبار الأطفال'));
      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      expect(find.text('فتح طابور الحجز'), findsOneWidget);
      expect(find.text('العدد الأقصى للحالات'), findsNothing);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ وفتح الحجز'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'العدد الأقصى للحالات'),
        '١٢',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'رسوم الزيارة بالدينار الليبي'),
        '25.500',
      );
      await tester.pumpAndSettle();
      await capture(tester, preview, 'queue-wizard');
      await tester.tap(find.text('حفظ وفتح الحجز'));
      await tester.pumpAndSettle();
      expect(saved, containsPair('schedule_date', '2026-11-25'));
      expect(saved, containsPair('facility_doctor_id', 52));
      expect(saved, containsPair('max_cases', 12));
      expect(saved, containsPair('fee_minor', 25500));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '320px RTL shifts calendar filters days and creates on the selected day',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateUtils.dateOnly(DateTime.now());
      DateTime? created;
      final preview = GlobalKey();
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: RepaintBoundary(
              key: preview,
              child: ManagementWorkspace(
                tab: 'shifts',
                rows: [
                  {
                    'id': 1,
                    'doctor_name': 'طبيب اليوم للاختبار',
                    'specialty': 'العيون',
                    'schedule_date': managementDate(now),
                    'period': 'morning',
                    'start_minutes': 540,
                    'end_minutes': 780,
                    'max_cases': 10,
                    'active_bookings': 4,
                    'fee_minor': 25000,
                  },
                  {
                    'id': 2,
                    'doctor_name': 'طبيب الغد للاختبار',
                    'specialty': 'الأطفال',
                    'schedule_date': managementDate(
                      now.add(const Duration(days: 1)),
                    ),
                    'period': 'evening',
                  },
                ],
                onEdit: (_) {},
                onRemove: (_) {},
                onReview: (_, _) {},
                onCreateShift: (d) => created = d,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await capture(tester, preview, 'calendar-320');
      await tester.scrollUntilVisible(
        find.text('طبيب اليوم للاختبار'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('طبيب الغد للاختبار'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('إضافة فترة / فتح طابور الحجز'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('إضافة فترة / فتح طابور الحجز'));
      expect(created, now);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('booking filters query server history and offer pagination', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <Map<String, String>>[];
    final preview = GlobalKey();
    await tester.pumpWidget(
      LibyaHealthApp(
        initialScreen: Scaffold(
          body: RepaintBoundary(
            key: preview,
            child: ManagementWorkspace(
              tab: 'bookings',
              total: 40,
              rows: const [
                {
                  'id': 7,
                  'user_name': 'مريض للاختبار',
                  'doctor_name': 'طبيب تجريبي',
                  'contact_phone': '0900000000',
                  'requested_date': '2026-11-25',
                  'arrival_time': '10:30',
                  'queue_number': 3,
                  'status': 'pending',
                },
              ],
              bookingSearch: (p) async {
                calls.add(p);
                return {'items': [], 'total': 0};
              },
              onEdit: (_) {},
              onRemove: (_) {},
              onReview: (_, _) {},
              onCreateShift: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture(tester, preview, 'booking-dashboard');
    await tester.enterText(find.byType(TextField), '091234');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(calls.last['q'], '091234');
    await tester.ensureVisible(find.text('المثبتة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المثبتة'));
    await tester.pumpAndSettle();
    expect(calls.last['status'], 'confirmed');
    expect(calls.last['page'], '1');
    expect(tester.takeException(), isNull);
  });
}
