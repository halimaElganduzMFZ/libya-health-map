import 'package:flutter/services.dart';

class AppointmentReminders {
  static const channel = MethodChannel('ly.libyahealth/reminders');
  static void Function()? onOpenAppointments;
  static void listen() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'openAppointments') onOpenAppointments?.call();
    });
  }

  static Future<int?> launchTab() async {
    try {
      return await channel
          .invokeMethod<int>('launchTab')
          .timeout(const Duration(seconds: 1));
    } catch (_) {
      return null;
    }
  }

  static Future<List<String>> keys() async {
    try {
      return (await channel
              .invokeListMethod<String>('list')
              .timeout(const Duration(seconds: 2))) ??
          [];
    } catch (_) {
      return [];
    }
  }

  static int arrivalMillis(Map<String, dynamic> row) =>
      (row['arrival_epoch_ms'] as num?)?.toInt() ??
      DateTime.parse('${row['requested_date']}T${row['arrival_time']}+02:00')
          .millisecondsSinceEpoch;
  static Future<String> enable({
    required int userId,
    required int id,
    required int arrival,
    required String doctor,
    required String facility,
  }) async {
    if (arrival <= DateTime.now().millisecondsSinceEpoch) return 'past';
    try {
      final allowed = await channel.invokeMethod<bool>('permission');
      if (allowed != true) return 'permission_denied';
      return await schedule(
        userId: userId,
        id: id,
        arrival: arrival,
        doctor: doctor,
        facility: facility,
      );
    } catch (_) {
      return 'unavailable';
    }
  }

  static Future<String> schedule({
    required int userId,
    required int id,
    required int arrival,
    required String doctor,
    required String facility,
  }) async {
    try {
      return await channel
              .invokeMethod<String>('schedule', {
                'userId': userId,
                'id': id,
                'arrival': arrival,
                'doctor': doctor,
                'facility': facility,
              })
              .timeout(const Duration(seconds: 3)) ??
          'unavailable';
    } catch (_) {
      return 'unavailable';
    }
  }

  static Future<void> cancel(int userId, int id) async {
    try {
      await channel
          .invokeMethod<void>('cancel', {'userId': userId, 'id': id})
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      await channel
          .invokeMethod<void>('clear')
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  static Future<void> settings() async {
    try {
      await channel.invokeMethod<void>('settings');
    } catch (_) {}
  }

  static Future<void> sync(int userId, List<Map<String, dynamic>> rows) async {
    for (final key in await keys()) {
      final parts = key.split(':');
      if (parts.length != 2) continue;
      final owner = int.tryParse(parts[0]), id = int.tryParse(parts[1]);
      if (owner == null || id == null) continue;
      final row = rows.where((r) => r['id'] == id).firstOrNull;
      if (owner != userId ||
          row == null ||
          !['pending', 'confirmed'].contains(row['status']) ||
          arrivalMillis(row) <= DateTime.now().millisecondsSinceEpoch) {
        await cancel(owner, id);
        continue;
      }
      await schedule(
        userId: userId,
        id: id,
        arrival: arrivalMillis(row),
        doctor: row['doctor_name'] as String,
        facility: row['facility_name'] as String,
      );
    }
  }
}
