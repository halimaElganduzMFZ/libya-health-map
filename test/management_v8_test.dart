import 'package:flutter/material.dart';

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/widgets/entity_editor.dart';
import 'package:libya_health/widgets/management_workspace.dart';
import 'package:libya_health/widgets/management_statistics.dart';
import 'package:libya_health/widgets/pagination.dart';

import 'management_v7_test.dart' as preview;

Map<String, dynamic> sampleStats() => {
  'from': '2026-12-10',
  'to': '2026-12-16',
  'today': '2026-12-16',
  'total_bookings': 42,
  'booking_counts': {
    'pending': 14,
    'confirmed': 21,
    'cancelled': 7,
    'rejected': 0,
  },
  'team': {'doctors': 12, 'clinics': 6},
  'sessions': {'sessions': 28, 'open_sessions': 14, 'capacity': 280},
  'verified_payments': {'count': 10, 'amount_minor': 250000},
  'payment_counts': {'submitted': 3, 'paid': 10, 'rejected': 1},
  'top_doctors': [
    {'name': 'طبيب عرض للاختبار', 'total': 12, 'confirmed': 8},
  ],
  'daily': [
    for (var i = 0; i < 7; i++)
      {
        'day': '2026-12-${16 - i}',
        'total': [3, 5, 8, 4, 9, 6, 7][i],
        'pending': [1, 2, 3, 1, 3, 2, 2][i],
        'confirmed': [2, 2, 4, 2, 5, 3, 3][i],
      },
  ],
};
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
  testWidgets('statistics tabs fit 320px and preserve exact drill-down range', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, String>? selected;
    final key = GlobalKey();
    await tester.pumpWidget(
      LibyaHealthApp(
        initialScreen: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: ManagementStatistics(
              initial: sampleStats(),
              load: (p) async => sampleStats(),
              onBookings: (p) => selected = p,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await preview.capture(tester, key, 'v8-statistics');
    await tester.scrollUntilVisible(
      find.text('غير المؤكدة'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('غير المؤكدة'));
    await tester.pumpAndSettle();
    expect(selected, {
      'status': 'pending',
      'from': '2026-12-10',
      'to': '2026-12-16',
    });
    await tester.scrollUntilVisible(
      find.text('التحويلات'),
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('التحويلات'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('المبالغ المتحقق منها'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('250.000 د.ل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('search in editor retains hidden field values and tab edits', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? saved;
    final key = GlobalKey();
    await tester.pumpWidget(
      LibyaHealthApp(
        initialScreen: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: EntityEditor(
              title: 'تعديل بيانات الطبيب',
              labels: const {
                'full_name': 'اسم الطبيب',
                'specialty_id': 'العيادة / التخصص',
                'qualifications': 'المؤهلات',
                'experience_years': 'سنوات الخبرة',
                'biography': 'نبذة الطبيب',
              },
              initial: const {
                'full_name': 'طبيب اختبار',
                'specialty_id': 1,
                'qualifications': 'مؤهل قديم',
                'experience_years': 7,
                'biography': 'نبذة محفوظة',
              },
              choices: const {
                'specialty_id': {'1': 'العيون', '2': 'الأطفال'},
              },
              sections: const {
                'الأساسية': ['full_name', 'specialty_id'],
                'الخبرة': ['qualifications', 'experience_years'],
                'النبذة': ['biography'],
              },
              save: (p) async {
                saved = p;
                return false;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('العيون'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'ابحث داخل حقول التعديل'),
      'المؤهلات',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-full_name')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('edit-qualifications')),
      'مؤهل محدّث',
    );
    await tester.pumpAndSettle();
    await preview.capture(tester, key, 'v8-doctor-edit-search');
    await tester.tap(find.text('حفظ البيانات'));
    await tester.pumpAndSettle();
    expect(saved, containsPair('qualifications', 'مؤهل محدّث'));
    expect(saved, containsPair('full_name', 'طبيب اختبار'));
    expect(saved, containsPair('specialty_id', '1'));
    expect(saved, containsPair('biography', 'نبذة محفوظة'));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'pending tab groups dates descending and paging preserves search',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final calls = <Map<String, String>>[];
      final rows = <Map<String, dynamic>>[
        {
          'id': 1,
          'user_name': 'طلب أحدث',
          'doctor_name': 'طبيب اختبار',
          'contact_phone': '0900000000',
          'requested_date': '2026-12-20',
          'arrival_time': '10:30',
          'status': 'pending',
          'queue_number': 1,
        },
        {
          'id': 2,
          'user_name': 'طلب أقدم',
          'doctor_name': 'طبيب اختبار',
          'contact_phone': '0900000000',
          'requested_date': '2026-12-19',
          'arrival_time': '10:30',
          'status': 'pending',
          'queue_number': 2,
        },
      ];
      final key = GlobalKey();
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: ManagementWorkspace(
                tab: 'bookings',
                rows: rows,
                total: 42,
                initialStatus: 'pending',
                metadata: const {'per_page': 20},
                collectionSearch: (p) async {
                  calls.add(p);
                  return {'items': rows, 'total': 42, 'per_page': 20};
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
      expect(find.text('غير المؤكدة'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'طبيب');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('الصفحة التالية'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('الصفحة التالية'));
      await tester.pumpAndSettle();
      expect(calls.last['page'], '2');
      expect(calls.last['q'], 'طبيب');
      expect(calls.last['status'], 'pending');
      expect(tester.takeException(), isNull);
      await preview.capture(tester, key, 'v8-bookings-by-day');
    },
  );
  testWidgets(
    'local pagination does not hide matching records past first page',
    (tester) async {
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: SingleChildScrollView(
              child: PagedItems<int>(
                items: List.generate(25, (i) => i),
                identity: 'all',
                builder: (context, n, i) => ListTile(title: Text('سجل $n')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('سجل 0'), findsOneWidget);
      expect(find.text('سجل 10'), findsNothing);
      await tester.ensureVisible(find.byTooltip('الصفحة التالية'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('الصفحة التالية'));
      await tester.pumpAndSettle();
      expect(find.text('سجل 10'), findsOneWidget);
      expect(find.text('سجل 0'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
