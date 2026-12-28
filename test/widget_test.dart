import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/data/doctor_schedule.dart';
import 'package:libya_health/data/al_basar_schedule.dart';
import 'package:libya_health/data/al_hikma_schedule.dart';
import 'package:libya_health/data/hakim_schedule.dart';
import 'package:libya_health/widgets/doctor_card.dart';
import 'package:libya_health/data/directory.dart';
import 'package:libya_health/screens/schedule_screen.dart';
import 'package:libya_health/screens/launch_screen.dart';

void main() {
  setUpAll(() async {
    final fonts = FontLoader('Tajawal');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Tajawal-$weight.ttf'));
    }
    await fonts.load();
  });
  test('Hakim display week has no guessed Wednesday or emergency hours', () {
    final rows = hakimSchedule();
    expect(rows.length, 104);
    expect(
      rows.every(
        (s) =>
            s.date.year == 2026 &&
            s.date.month == 10 &&
            s.date.day >= 17 &&
            s.date.day <= 23,
      ),
      isTrue,
    );
    expect(
      rows.where(
        (s) =>
            s.date.weekday == DateTime.wednesday ||
            s.date.weekday == DateTime.friday,
      ),
      isEmpty,
    );
    final emergency = rows.where((s) => s.period == ShiftPeriod.emergency);
    expect(emergency.length, 19);
    expect(
      emergency.every((s) => s.startMinutes == null && s.endMinutes == null),
      isTrue,
    );
    final night = rows.firstWhere(
      (s) => s.date.day == 18 && s.period == ShiftPeriod.night,
    );
    expect(night.start, '20:00');
    expect(night.endsAt, DateTime(2026, 10, 19));
    expect(rows.every((s) => s.sourceNote!.contains('أسبوع عرض')), isTrue);
    expect(hakimFacility.latitude, 32.364461450948);
    expect(hakimFacility.longitude, 15.098510002706);
    expect(hakimFacility.coordinatesVerified, isFalse);
  });
  testWidgets('Alpha shows services and contact without an invented roster', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const LibyaHealthApp(
        initialScreen: VisitScreen(
          facility: alphaFacility,
          specialty: 'العلاج الطبيعي',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(alphaFacility.name), findsOneWidget);
    expect(find.text('0922330550'), findsOneWidget);
    expect(find.text(alphaFacility.hours), findsOneWidget);
    expect(find.text('جدول العيادات'), findsNothing);
    expect(find.text('اختر موعد زيارتك'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('مواعيد الجلسات والمعالجين'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('إعادة التأهيل الحركي'), findsOneWidget);
    expect(find.byType(DoctorAppointmentCard), findsNothing);
    expect(find.text('عرض تفاصيل الطبيب'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test('Hikma schedules retain dates, distinct periods and unknown hours', () {
    final shifts = alHikmaSchedule();
    expect(shifts.length, 455);
    expect(shifts.map((s) => s.date).toSet().length, 7);
    expect(
      shifts.every(
        (s) =>
            s.date.year == 2026 &&
            s.date.month == 10 &&
            s.date.day >= 12 &&
            s.date.day <= 18,
      ),
      isTrue,
    );
    expect(
      shifts.every(
        (s) =>
            s.startMinutes == null &&
            s.endMinutes == null &&
            s.endsAt == null &&
            !s.overnight,
      ),
      isTrue,
    );
    expect(
      shifts
          .where((s) => s.date.day == 18 && s.specialty == 'العيون')
          .map((s) => s.name),
      containsAll(['بهاء شاكر', 'منى دريهوم', 'مالك النجار', 'محمد أبوزريبة']),
    );
    expect(
      shifts
          .where((s) => s.date.day == 18 && s.name == 'محمد بن حليم')
          .map((s) => s.period)
          .toSet(),
      {ShiftPeriod.morning, ShiftPeriod.midday},
    );
    expect(shifts.where((s) => s.date.day == 17).length, 80);
    expect(shifts.where((s) => s.date.day == 12).length, 67);
  });

  testWidgets(
    'Hikma doctor details show source period without fabricated time',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final shift = alHikmaSchedule().firstWhere(
        (s) => s.date.day == 18 && s.period == ShiftPeriod.midday,
      );
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: DoctorAppointmentCard(
              shift: shift,
              facility: alHikmaFacility,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الساعات غير مذكورة'), findsOneWidget);
      await tester.tap(find.text('عرض تفاصيل الطبيب'));
      await tester.pumpAndSettle();
      expect(find.text('تفاصيل الطبيب'), findsOneWidget);
      expect(find.text('الظهيرة + المسائية'), findsWidgets);
      expect(find.text('18 أكتوبر 2026'), findsOneWidget);
      expect(find.textContaining('0910333070'), findsOneWidget);
      expect(find.textContaining('0923304078'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  test('Al Basar source schedule preserves hours and dated substitution', () {
    final sunday = alBasarSchedule(DateTime(2026, 10, 18))
        .where((s) => sameDay(s.date, DateTime(2026, 10, 18)))
        .toList();
    expect(sunday.length, 6);
    final night = sunday.singleWhere((s) => s.period == ShiftPeriod.night);
    expect(night.name, 'د. أحمد سويسي');
    expect(night.clinicNumber, 1);
    expect(night.start, '20:00');
    expect(night.endMinutes, isNull);
    expect(night.endsAt, isNull);
    expect(night.overnight, isFalse);
    expect(night.sourceNote, contains('بدل'));
    final nextSunday = alBasarSchedule(DateTime(2026, 10, 25))
        .where((s) => sameDay(s.date, DateTime(2026, 10, 25)));
    expect(
      nextSunday.singleWhere((s) => s.period == ShiftPeriod.night).name,
      'د. امحمد الرمالي',
    );
    expect(nextSunday.first.sourceNote, contains('غير مؤرخة'));
    final all = alBasarSchedule(DateTime(2026, 10, 18));
    expect(all.length, 36);
    expect(
      all.where((s) => s.date.weekday == DateTime.friday).single.start,
      '16:00',
    );
    expect(all.every((s) => s.endMinutes == null), isTrue);
  });
  testWidgets('category to facility to dated doctors and route status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const LibyaHealthApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ رحلتك'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأسنان'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('عيادة الابتسامة التجريبية'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('عيادة الابتسامة التجريبية'), findsOneWidget);
    expect(find.text('مستشفى النور التجريبي'), findsNothing);
    await tester.ensureVisible(find.text('عيادة الابتسامة التجريبية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عيادة الابتسامة التجريبية'));
    await tester.pumpAndSettle();
    expect(find.text('جدول العيادات'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('الفترة الصباحية'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(demoDoctorNames.first), findsWidgets);
    await tester.ensureVisible(find.text('عرض تفاصيل الطبيب').first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض تفاصيل الطبيب').first);
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل الطبيب'), findsOneWidget);
    expect(find.text('التخصص: الأسنان'), findsWidgets);
    await tester.tap(find.text('العودة إلى الجدول'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عرض الوجهة والمسار'));
    await tester.pumpAndSettle();
    expect(find.text('رحلتك إلى الرعاية'), findsOneWidget);
    expect(
      find.textContaining('لا تتوفر تحديثات طرق متحقق منها حاليًا'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الرئيسية'));
    await tester.pumpAndSettle();
    expect(find.text('كيف نساعدك اليوم؟'), findsOneWidget);
  });

  testWidgets('calendar filters period and date and handles overnight shifts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Tajawal'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: VisitScreen(
            facility: demoFacilities.last,
            specialty: 'الأسنان',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ليلي').first);
    await tester.tap(find.text('ليلي').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('تنتهي في اليوم التالي'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('الفترة الليلية'), findsOneWidget);
    expect(find.text('الفترة الصباحية'), findsNothing);
    await tester.scrollUntilVisible(
      find.byTooltip('الأسبوع التالي'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(find.byTooltip('الأسبوع التالي')), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الأسبوع التالي').hitTestable());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('لا توجد مواعيد معروضة لهذا الاختيار'),
      170,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('الفترة الليلية'), findsNothing);
    await tester.scrollUntilVisible(
      find.byTooltip('اختيار تاريخ'),
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(find.byTooltip('اختيار تاريخ')), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('اختيار تاريخ').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('العودة إلى اليوم'), findsOneWidget);
    await tester.tap(find.text('العودة إلى اليوم'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('تنتهي في اليوم التالي'),
      170,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('الفترة الليلية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cold startup waits for a non-zero Android viewport', (
    tester,
  ) async {
    tester.view.physicalSize = Size.zero;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const LibyaHealthApp());
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.text('ابدأ رحلتك'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('night shift ends on next calendar day across month boundary', () {
    final shift = DoctorShift(
      name: 'مثال',
      specialty: 'الأسنان',
      date: DateTime(2026, 10, 31),
      period: ShiftPeriod.night,
      startMinutes: 22 * 60,
      endMinutes: 2 * 60,
    );
    expect(shift.endsAt, DateTime(2026, 11, 1, 2));
  });

  testWidgets('intro tolerates viewport and reduced-motion changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final reduced = ValueNotifier(false);
    addTearDown(reduced.dispose);
    await tester.pumpWidget(
      LibyaHealthApp(
        initialScreen: ValueListenableBuilder<bool>(
          valueListenable: reduced,
          builder: (context, disabled, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: disabled),
            child: child!,
          ),
          child: const StartScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    tester.view.physicalSize = const Size(360, 760);
    await tester.pump();
    reduced.value = true;
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('launch-moving-mark'))).width,
      lessThan(40),
    );
    reduced.value = false;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('travelling logo remains inside stage and shrinks on arrival', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const LibyaHealthApp());
    final stage = find.byKey(const ValueKey('launch-route-stage'));
    final mark = find.byKey(const ValueKey('launch-moving-mark'));
    final initialWidth = tester.getSize(mark).width;
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 220));
      final outer = tester.getRect(stage);
      final inner = tester.getRect(mark);
      expect(outer.contains(inner.topLeft), isTrue);
      expect(outer.contains(inner.bottomRight), isTrue);
    }
    expect(tester.getSize(mark).width, lessThan(initialWidth * .6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('laboratory flow does not present a doctor schedule', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const LibyaHealthApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ رحلتك'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('المختبرات الطبية'), 200);
    await tester.ensureVisible(find.text('المختبرات الطبية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المختبرات الطبية'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('مختبر التحاليل التجريبي'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('مختبر التحاليل التجريبي'));
    await tester.pumpAndSettle();
    expect(find.text('خدمات المختبر'), findsOneWidget);
    expect(find.text('طبيب تجريبي'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
