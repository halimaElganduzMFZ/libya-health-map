import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/routing.dart';
import 'brand_mark.dart';

class JourneyMap extends StatefulWidget {
  const JourneyMap({
    super.key,
    required this.state,
    required this.onPick,
    required this.onSelect,
    required this.onTileError,
  });
  final Map<String, dynamic> state;
  final void Function(String, GeoPoint) onPick;
  final ValueChanged<int> onSelect;
  final VoidCallback onTileError;
  @override
  State<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<JourneyMap> {
  MethodChannel? channel;
  Future<void> render() async {
    try {
      await channel?.invokeMethod<void>('render', widget.state);
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant JourneyMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    render();
  }

  @override
  void dispose() {
    channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || !Platform.isAndroid) {
      return Container(
        color: const Color(0xFFEDF2F8),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 66, color: brandBlue),
            SizedBox(height: 12),
            Text(
              'الخريطة التفاعلية على هاتف Android',
              style: TextStyle(color: brandInk),
            ),
            Text(
              'معاينة الواجهة على الكمبيوتر',
              style: TextStyle(fontSize: 11, color: Color(0xFF8793A7)),
            ),
          ],
        ),
      );
    }
    return AndroidView(
      viewType: 'ly.libyahealth/journey_map',
      layoutDirection: TextDirection.ltr,
      onPlatformViewCreated: (id) {
        channel = MethodChannel('ly.libyahealth/route_map_$id');
        channel!.setMethodCallHandler((call) async {
          if (!mounted) return;
          if (call.method == 'tileError') {
            widget.onTileError();
            return;
          }
          if (call.method != 'event') return;
          final e =
              jsonDecode(call.arguments as String) as Map<String, dynamic>;
          if (e['type'] == 'ready') {
            render();
          } else if (e['type'] == 'pick') {
            widget.onPick(
              e['kind'] as String,
              GeoPoint(
                (e['latitude'] as num).toDouble(),
                (e['longitude'] as num).toDouble(),
              ),
            );
          } else if (e['type'] == 'select') {
            widget.onSelect((e['index'] as num).toInt());
          }
        });
        render();
      },
    );
  }
}
