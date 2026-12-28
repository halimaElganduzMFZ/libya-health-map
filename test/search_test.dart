import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/data/directory.dart';
import 'package:libya_health/data/doctor_schedule.dart';
import 'package:libya_health/data/facility_search.dart';
import 'package:libya_health/data/example_doctor_profile.dart';
import 'package:libya_health/screens/advanced_search_screen.dart';
import 'package:libya_health/screens/directory_screen.dart';

void main() {
  test(
    'multispecialty category excludes single specialty hospitals and centers',
    () {
      expect(matchesSpecialty(alHikmaFacility, 'مصحات بكافة التخصصات'), isTrue);
      for (final facility in [alBasarFacility, hakimFacility, alphaFacility]) {
        expect(matchesSpecialty(facility, 'مصحات بكافة التخصصات'), isFalse);
      }
    },
  );
  test('Arabic search ignores diacritics, hamza and word order and combines filters', () async {
    expect(matchesWords('مركز آلفا للعلاج الطبيعي', 'الفا طبيعي'), isTrue);
    expect(matchesWords('شارع بنغازي، مصراتة', 'مِصْرَاتَه بنغازى'), isTrue);
    final doctors = await DoctorSearchRepository().load();
    const f = FacilitySearchFilter(
      address: 'بنغازي',
      specialty: 'الأسنان',
      type: 'مستشفى',
    );
    final results = demoFacilities.where(
      (facility) => f.matches(facility, doctors, {}),
    );
    expect(results.map((f) => f.id), [1004]);
    expect(
      const FacilitySearchFilter(
        address: 'بنغازي',
        specialty: 'العيون',
      ).matches(hakimFacility, doctors, {}),
      isFalse,
    );
    expect(
      const FacilitySearchFilter(doctor: 'زياد المحجوب')
          .matches(hakimFacility, doctors, {}),
      isTrue,
    );
    expect(
      const FacilitySearchFilter(savedOnly: true)
          .matches(hakimFacility, doctors, {}),
      isFalse,
    );
  });
  test('every indexed doctor has stable varied presentation data', () async {
    final doctors = await DoctorSearchRepository().load();
    final variations = <String>{};
    for (final d in doctors) {
      final p = ExampleDoctorProfile(d.name, d.specialty);
      expect(p.qualifications.length, 3);
      expect(p.interests, isNotEmpty);
      expect(
        p.experience,
        ExampleDoctorProfile(d.name, d.specialty).experience,
      );
      variations.add('${p.experience}|${p.qualification}|${p.approach}');
    }
    expect(variations.length, greaterThan(20));
  });
  test('API parsing retains requested date and unknown hours', () {
    final shift = DoctorShift.fromJson({
      'doctor_name': 'اسم من المصدر',
      'specialty': 'العيون',
      'requested_date': '2026-10-25',
      'schedule_date': null,
      'period': 'night',
      'start_minutes': 1200,
      'end_minutes': null,
      'source_note': 'مرجع أسبوعي',
    });
    expect(shift.date, DateTime(2026, 10, 25));
    expect(shift.endMinutes, isNull);
    expect(shift.overnight, isFalse);
  });
  testWidgets(
    'street search opens matching facility and reset restores results',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const LibyaHealthApp(initialScreen: AdvancedSearchScreen()),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'شارع بنغازي');
      await tester.pumpAndSettle();
      expect(find.text('1 مرفق يطابق بحثك'), findsOneWidget);
      expect(find.text(hakimFacility.name), findsOneWidget);
      expect(find.text(alBasarFacility.name), findsNothing);
      await tester.tap(find.text('مسح الكل'));
      await tester.pumpAndSettle();
      expect(find.text('8 مرفق يطابق بحثك'), findsOneWidget);
      await tester.tap(find.text('تخصيص البحث'));
      await tester.pumpAndSettle();
      expect(find.text('كل المرافق'), findsOneWidget);
      expect(find.text('1001'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('filter-التخصص')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('الأسنان').hitTestable(),
        160,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('الأسنان').hitTestable().last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض النتائج'));
      await tester.pumpAndSettle();
      expect(find.text('3 مرفق يطابق بحثك'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('multispecialty directory lists Hikma without Basar or Alpha', (
    tester,
  ) async {
    await tester.pumpWidget(
      const LibyaHealthApp(
        initialScreen: DirectoryScreen(
          initialSpecialty: 'مصحات بكافة التخصصات',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(alHikmaFacility.name), findsOneWidget);
    expect(find.text(alBasarFacility.name), findsNothing);
    expect(find.text(alphaFacility.name), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
