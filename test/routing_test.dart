import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/data/appointment_reminders.dart';
import 'package:libya_health/data/directory.dart';
import 'package:libya_health/data/routing.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/screens/visit_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('OSRM geometry preserves longitude/latitude and computes progress', () {
    final route = RoutePlan.fromJson({
      'distance': 1112,
      'duration': 120,
      'geometry': {
        'coordinates': [
          [15.0, 32.0],
          [15.0, 32.01],
        ],
      },
      'legs': [
        {
          'steps': [
            {
              'distance': 1100,
              'name': 'شارع الاختبار',
              'maneuver': {'type': 'depart'},
            },
            {
              'distance': 12,
              'name': '',
              'maneuver': {'type': 'arrive'},
            },
          ],
        },
      ],
    });
    expect(route.points.first.latitude, 32);
    final midpoint = route.progress(const GeoPoint(32.005, 15));
    expect(midpoint.fraction, closeTo(.5, .001));
    expect(midpoint.offRoute, lessThan(1));
    expect(
      route.progress(const GeoPoint(32.005, 15.01)).offRoute,
      greaterThan(900),
    );
    expect(route.progress(const GeoPoint(31.99, 15)).fraction, 0);
    expect(route.progress(const GeoPoint(32.02, 15)).fraction, 1);
    expect(route.nextStep(.5)!.instruction, contains('شارع الاختبار'));
    expect(instructionFor('turn', 'left', ''), 'انعطف يسارًا');
  });
  test('Only established facility references get destination coordinates', () {
    expect(facilityDestination(alBasarFacility), isNotNull);
    expect(facilityDestination(alphaFacility), isNotNull);
    expect(facilityDestination(hakimFacility), isNotNull);
    expect(facilityDestination(alHikmaFacility), isNull);
    expect(alBasarFacility.coordinatesVerified, isFalse);
  });
  test('Arrival fallback is Tripoli time regardless of device zone', () {
    expect(
      AppointmentReminders.arrivalMillis({
        'requested_date': '2026-10-21',
        'arrival_time': '10:15:00',
      }),
      DateTime.utc(2026, 10, 21, 8, 15).millisecondsSinceEpoch,
    );
  });
  test('Reminder denial never schedules and sync cancels other owner/cancelled requests', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppointmentReminders.channel, (call) async {
          calls.add(call);
          if (call.method == 'permission') return false;
          if (call.method == 'list') return ['9:1', '2:3'];
          return null;
        });
    final status = await AppointmentReminders.enable(
      userId: 2,
      id: 3,
      arrival: DateTime.now()
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch,
      doctor: 'اختبار',
      facility: 'اختبار',
    );
    expect(status, 'permission_denied');
    expect(calls.any((c) => c.method == 'schedule'), false);
    await AppointmentReminders.sync(2, [
      {'id': 3, 'status': 'cancelled'},
    ]);
    expect(calls.where((c) => c.method == 'cancel').map((c) => c.arguments), [
      {'userId': 9, 'id': 1},
      {'userId': 2, 'id': 3},
    ]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppointmentReminders.channel, null);
  });
  testWidgets('Route screen fits a small phone and leaves space below CTA', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LibyaHealthApp(
        initialScreen: RoutePreviewScreen(facility: alHikmaFacility),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('اختر نقطة الوصول'), findsOneWidget);
    final bottom = tester.getBottomLeft(find.byType(FilledButton)).dy;
    expect(720 - bottom, greaterThanOrEqualTo(32));
    await tester.pumpWidget(const SizedBox());
  });
}
