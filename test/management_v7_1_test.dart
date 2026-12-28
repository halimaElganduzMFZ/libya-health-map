import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/widgets/management_calendar.dart';
import 'package:libya_health/widgets/management_workspace.dart';
import 'package:libya_health/widgets/shift_editor.dart';

String clinic(int i) => 'العيادة التخصصية ${i.toString().padLeft(2, '0')}';
String doctor(int i) => 'طبيب نتائج العيادة $i';

void main() {
  testWidgets(
    'long clinic selector reveals and focuses the first doctor without selecting them',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: ShiftEditor(
              date: DateTime(2026, 11, 25),
              doctors: [
                for (var i = 1; i <= 28; i++)
                  {
                    'assignment_id': i,
                    'full_name': doctor(i),
                    'specialty': clinic(i),
                  },
              ],
              save: (_) async => false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(doctor(1)).hitTestable(), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, clinic(1)));
      await tester.pumpAndSettle();
      expect(find.text(doctor(1)).hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(find.text(doctor(1)))).hasFocus, isTrue);
      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      expect(find.text('اختر الطبيب من القائمة أولًا.'), findsOneWidget);
      await tester.tap(find.text(doctor(1)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, clinic(2)));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, clinic(2)));
      await tester.pumpAndSettle();
      expect(find.text(doctor(2)).hitTestable(), findsOneWidget);
      expect(find.text(doctor(1)), findsNothing);
      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      // A doctor previously picked in another clinic must not carry over.
      expect(find.text('اختر الطبيب من القائمة أولًا.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'management clinic filter moves results into view on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final today = managementDate(DateTime.now());
      await tester.pumpWidget(
        LibyaHealthApp(
          initialScreen: Scaffold(
            body: ManagementWorkspace(
              tab: 'shifts',
              rows: [
                for (var i = 1; i <= 24; i++)
                  {
                    'id': i,
                    'doctor_name': doctor(i),
                    'specialty': clinic(i),
                    'schedule_date': today,
                    'period': 'morning',
                    'start_minutes': 540,
                    'end_minutes': 780,
                    'max_cases': 0,
                  },
              ],
              onEdit: (_) {},
              onRemove: (_) {},
              onReview: (_, _) {},
              onCreateShift: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final chip = find.widgetWithText(ChoiceChip, clinic(1));
      await tester.scrollUntilVisible(
        chip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // Keep the chip clear of the fixed footer before tapping its centre.
      await Scrollable.ensureVisible(tester.element(chip), alignment: .35);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text(doctor(1)).hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(find.text(doctor(1)))).hasFocus, isTrue);
      expect(find.text(doctor(2)), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
