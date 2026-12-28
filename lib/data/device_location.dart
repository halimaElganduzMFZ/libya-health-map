import 'dart:async';

import 'package:flutter/services.dart';

import 'routing.dart';

class LocationFix {
  const LocationFix(this.point, this.accuracy, this.time);
  final GeoPoint point;
  final double? accuracy;
  final DateTime time;
  factory LocationFix.fromJson(Map<dynamic, dynamic> json) => LocationFix(
    GeoPoint(
      (json['latitude'] as num).toDouble(),
      (json['longitude'] as num).toDouble(),
    ),
    (json['accuracy'] as num?)?.toDouble(),
    DateTime.fromMillisecondsSinceEpoch((json['timestamp'] as num).toInt()),
  );
}

class DeviceLocation {
  static const channel = MethodChannel('ly.libyahealth/location');
  static final updates = StreamController<LocationFix>.broadcast();
  static bool initialized = false;
  static void initialize() {
    if (initialized) return;
    initialized = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'location') {
        updates.add(LocationFix.fromJson(call.arguments as Map));
      }
    });
  }

  static Future<void> start() async {
    initialize();
    await channel.invokeMethod<void>('start');
  }

  static Future<void> stop() async {
    try {
      await channel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  static Future<void> settings() async {
    try {
      await channel.invokeMethod<void>('settings');
    } catch (_) {}
  }
}
