import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'directory.dart';

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude, longitude;
  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
  };
  List<double> get pair => [latitude, longitude];
  double distanceTo(GeoPoint other) {
    double rad(double v) => v * math.pi / 180;
    final a =
        math.pow(math.sin(rad(other.latitude - latitude) / 2), 2) +
        math.cos(rad(latitude)) *
            math.cos(rad(other.latitude)) *
            math.pow(math.sin(rad(other.longitude - longitude) / 2), 2);
    return 6371000 *
        2 *
        math.atan2(math.sqrt(a.clamp(0, 1)), math.sqrt((1 - a).clamp(0, 1)));
  }
}

GeoPoint? facilityDestination(Facility f) {
  if (f.latitude != null && f.longitude != null) {
    return GeoPoint(f.latitude!, f.longitude!);
  }
  return switch (f.id) {
    1001 => const GeoPoint(32.3680375, 15.088390625),
    1003 => const GeoPoint(32.3876875, 15.080265625),
    _ => null,
  };
}

class JourneyStep {
  const JourneyStep(this.instruction, this.distance, this.type, this.modifier);
  final String instruction, type;
  final String? modifier;
  final double distance;
}

String instructionFor(String type, String? modifier, String road) {
  final direction = switch (modifier) {
    'left' => 'يسارًا',
    'right' => 'يمينًا',
    'slight left' => 'إلى اليسار قليلًا',
    'slight right' => 'إلى اليمين قليلًا',
    'sharp left' => 'يسارًا بانعطاف حاد',
    'sharp right' => 'يمينًا بانعطاف حاد',
    'uturn' => 'ارجع في الاتجاه المعاكس',
    _ => 'مباشرة',
  };
  final action = switch (type) {
    'depart' => 'ابدأ السير',
    'arrive' => 'اقتربت من الوجهة',
    'roundabout' || 'rotary' => 'عند الدوّار اتبع المخرج المحدد على المسار',
    'merge' => 'اندمج $direction',
    'fork' => 'عند التفرع اتجه $direction',
    'turn' => 'انعطف $direction',
    'end of road' => 'عند نهاية الطريق انعطف $direction',
    _ => 'تابع $direction',
  };
  return road.trim().isEmpty ? action : '$action • $road';
}

class RoutePlan {
  RoutePlan(this.distance, this.duration, this.points, this.steps) {
    cumulative = [0];
    for (var i = 1; i < points.length; i++) {
      cumulative.add(cumulative.last + points[i - 1].distanceTo(points[i]));
    }
  }
  final double distance, duration;
  final List<GeoPoint> points;
  final List<JourneyStep> steps;
  late final List<double> cumulative;
  factory RoutePlan.fromJson(Map<String, dynamic> json) => RoutePlan(
    (json['distance'] as num).toDouble(),
    (json['duration'] as num).toDouble(),
    ((json['geometry'] as Map)['coordinates'] as List)
        .map(
          (p) => GeoPoint((p[1] as num).toDouble(), (p[0] as num).toDouble()),
        )
        .toList(),
    [
      for (final leg in json['legs'] as List)
        for (final s in leg['steps'] as List)
          JourneyStep(
            instructionFor(
              s['maneuver']['type'] as String,
              s['maneuver']['modifier'] as String?,
              s['name'] as String? ?? '',
            ),
            (s['distance'] as num).toDouble(),
            s['maneuver']['type'] as String,
            s['maneuver']['modifier'] as String?,
          ),
    ],
  );
  ({double fraction, double offRoute}) progress(GeoPoint p) {
    var best = double.infinity, along = 0.0;
    final xScale = 111195 * math.cos(p.latitude * math.pi / 180);
    for (var i = 0; i < points.length - 1; i++) {
      final ax = (points[i].longitude - p.longitude) * xScale,
          ay = (points[i].latitude - p.latitude) * 111195;
      final bx = (points[i + 1].longitude - p.longitude) * xScale,
          by = (points[i + 1].latitude - p.latitude) * 111195;
      final dx = bx - ax, dy = by - ay, den = dx * dx + dy * dy;
      final t = den == 0 ? 0.0 : ((-ax * dx - ay * dy) / den).clamp(0.0, 1.0);
      final d = math.sqrt(math.pow(ax + t * dx, 2) + math.pow(ay + t * dy, 2));
      if (d < best) {
        best = d;
        along = cumulative[i] + t * (cumulative[i + 1] - cumulative[i]);
      }
    }
    return (
      fraction: cumulative.isEmpty || cumulative.last == 0
          ? 0.0
          : (along / cumulative.last).clamp(0.0, 1.0),
      offRoute: best,
    );
  }

  JourneyStep? nextStep(double fraction) {
    var total = 0.0;
    for (final step in steps) {
      total += step.distance;
      if (total > fraction * distance + 10) return step;
    }
    return steps.lastOrNull;
  }
}

class RoutingException implements Exception {
  const RoutingException(this.message);
  final String message;
}

class RoutingRepository {
  static const baseUrl = String.fromEnvironment(
    'ROUTING_BASE_URL',
    defaultValue: 'https://router.project-osrm.org/route/v1/driving',
  );
  static DateTime? _lastRequest;
  Future<List<RoutePlan>> load(GeoPoint origin, GeoPoint destination) async {
    if (origin.distanceTo(destination) > 150000) {
      throw const RoutingException(
        'نقطة الانطلاق بعيدة عن منطقة التجربة. اختر نقطة أقرب للمرفق.',
      );
    }
    final elapsed = _lastRequest == null
        ? 3000
        : DateTime.now().difference(_lastRequest!).inMilliseconds;
    if (elapsed < 1500) {
      await Future<void>.delayed(Duration(milliseconds: 1500 - elapsed));
    }
    _lastRequest = DateTime.now();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..userAgent = 'LibyaHealth/1.2 (+https://libyanhealthmap.ly)';
    try {
      final uri =
          Uri.parse(
            '$baseUrl/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}',
          ).replace(
            queryParameters: {
              'overview': 'full',
              'geometries': 'geojson',
              'steps': 'true',
              'alternatives': 'true',
            },
          );
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 15));
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) {
        throw const RoutingException(
          'خدمة المسارات التجريبية غير متاحة الآن. حاول مجددًا.',
        );
      }
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      final json = jsonDecode(text) as Map<String, dynamic>;
      if (json['code'] != 'Ok' || (json['routes'] as List).isEmpty) {
        throw const RoutingException('لم نعثر على مسار قيادة بين النقطتين.');
      }
      return (json['routes'] as List)
          .take(3)
          .map((r) => RoutePlan.fromJson(r as Map<String, dynamic>))
          .where((r) => r.points.length >= 2)
          .toList();
    } on RoutingException {
      rethrow;
    } catch (_) {
      throw const RoutingException(
        'تعذّر تحميل المسار. تحقق من الإنترنت وحاول مجددًا.',
      );
    } finally {
      client.close(force: true);
    }
  }
}
