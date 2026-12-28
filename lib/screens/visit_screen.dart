import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/directory.dart';
import '../data/routing.dart';
import '../data/device_location.dart';
import '../widgets/brand_mark.dart';
import '../widgets/journey_map.dart';

class RoutePreviewScreen extends StatefulWidget {
  const RoutePreviewScreen({super.key, required this.facility});
  final Facility facility;
  @override
  State<RoutePreviewScreen> createState() => _RoutePreviewScreenState();
}

class _RoutePreviewScreenState extends State<RoutePreviewScreen>
    with WidgetsBindingObserver {
  GeoPoint? destination, origin, routeOrigin;
  LocationFix? fix;
  List<RoutePlan> routes = [];
  int selected = 0, requestId = 0;
  bool loading = false,
      locating = false,
      tracking = false,
      wantsTracking = false,
      manualDestination = false,
      tilesFailed = false;
  String? pickMode, error;
  double fraction = 0;
  DateTime? lastCalculation;
  Timer? locationTimer;
  StreamSubscription<LocationFix>? subscription;
  RoutePlan? get route => routes.isEmpty ? null : routes[selected];
  @override
  void initState() {
    super.initState();
    destination = facilityDestination(widget.facility);
    WidgetsBinding.instance.addObserver(this);
    DeviceLocation.initialize();
    subscription = DeviceLocation.updates.stream.listen(onFix);
  }

  @override
  void dispose() {
    requestId++;
    locationTimer?.cancel();
    subscription?.cancel();
    DeviceLocation.stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && mounted) {
      DeviceLocation.stop();
      locationTimer?.cancel();
      setState(() {
        tracking = false;
        locating = false;
        wantsTracking = false;
      });
    }
  }

  Future<void> calculate() async {
    if (origin == null || destination == null || loading) return;
    final token = ++requestId;
    final requestedOrigin = origin!;
    lastCalculation = DateTime.now();
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await RoutingRepository().load(
        requestedOrigin,
        destination!,
      );
      if (!mounted || token != requestId) return;
      setState(() {
        routes = data;
        routeOrigin = requestedOrigin;
        selected = 0;
        fraction = 0;
        loading = false;
        if (data.isEmpty) error = 'لم نعثر على مسار بين النقطتين.';
      });
    } on RoutingException catch (e) {
      if (mounted && token == requestId) {
        setState(() {
          loading = false;
          routes = [];
          fraction = 0;
          error = e.message;
        });
      }
    }
  }

  void picked(String kind, GeoPoint point) {
    DeviceLocation.stop();
    locationTimer?.cancel();
    requestId++;
    setState(() {
      tracking = false;
      locating = false;
      wantsTracking = false;
      loading = false;
      error = null;
      routes = [];
      fraction = 0;
      pickMode = null;
      if (kind == 'destination') {
        destination = point;
        manualDestination = true;
      } else {
        origin = point;
        fix = null;
      }
    });
    calculate();
  }

  Future<void> locate({bool follow = false}) async {
    if (locating) return;
    setState(() {
      locating = true;
      wantsTracking = follow;
      error = null;
      pickMode = null;
    });
    try {
      await DeviceLocation.start();
      if (!mounted) return;
      if (!locating) return;
      locationTimer?.cancel();
      locationTimer = Timer(const Duration(seconds: 25), () {
        if (!mounted || !locating) return;
        DeviceLocation.stop();
        setState(() {
          locating = false;
          wantsTracking = false;
          error =
              'لم نحصل على موقع دقيق. يمكنك اختيار نقطة الانطلاق على الخريطة.';
        });
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        locating = false;
        wantsTracking = false;
        error = e.code == 'location_denied'
            ? 'لم يُسمح بالوصول إلى الموقع. يمكنك اختيار نقطة الانطلاق يدويًا.'
            : e.code == 'location_disabled'
            ? 'خدمة الموقع مغلقة. فعّلها أو اختر نقطة الانطلاق يدويًا.'
            : 'تعذّر تحديد موقعك الآن.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          locating = false;
          wantsTracking = false;
          error = 'تحديد الموقع متاح على هاتف Android. يمكنك تجربة اختيار نقطة يدويًا.';
        });
      }
    }
  }

  void onFix(LocationFix value) {
    if (!mounted || (!locating && !tracking)) return;
    if (DateTime.now().difference(value.time).inSeconds > 60) return;
    final wasMissing = origin == null;
    final starting = locating;
    setState(() {
      fix = value;
      origin = value.point;
    });
    if (value.accuracy == null || value.accuracy! > 150) {
      setState(
        () => error = 'إشارة الموقع تقريبية. انتظر دقة أفضل أو اختر نقطة الانطلاق يدويًا.',
      );
      return;
    }
    locationTimer?.cancel();
    final keepFollowing = tracking || wantsTracking;
    setState(() {
      locating = false;
      tracking = keepFollowing;
      wantsTracking = false;
      error = null;
    });
    if (!keepFollowing) DeviceLocation.stop();
    if (wasMissing ||
        route == null ||
        (starting &&
            routeOrigin != null &&
            routeOrigin!.distanceTo(value.point) > 40)) {
      calculate();
      return;
    }
    final progress = route!.progress(value.point);
    if (progress.offRoute > 90) {
      if (!loading &&
          (lastCalculation == null ||
              DateTime.now().difference(lastCalculation!).inSeconds >= 60)) {
        calculate();
      } else if (!loading) {
        setState(
          () => error =
              'أنت بعيد عن المسار المعروض؛ سنعيد حسابه عند توفر قراءة مستقرة.',
        );
      }
    } else {
      setState(() => fraction = progress.fraction);
    }
  }

  void stop() {
    DeviceLocation.stop();
    locationTimer?.cancel();
    setState(() {
      tracking = false;
      locating = false;
      wantsTracking = false;
    });
  }

  void choose(String mode) {
    stop();
    setState(() {
      pickMode = mode;
      error = null;
    });
  }

  void showSteps() {
    final current = route;
    if (current == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
            children: [
              const Text(
                'خطوات الطريق',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'إرشادات تقديرية من بيانات الطرق المفتوحة، دون ازدحام حي.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8793A7)),
              ),
              const SizedBox(height: 14),
              for (final step in current.steps)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    step.type == 'arrive'
                        ? Icons.flag_outlined
                        : step.modifier?.contains('left') == true
                        ? Icons.turn_left_rounded
                        : step.modifier?.contains('right') == true
                        ? Icons.turn_right_rounded
                        : Icons.straight_rounded,
                    color: brandBlue,
                  ),
                  title: Text(
                    step.instruction,
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    distanceText(step.distance),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = route;
    final remaining = current == null
        ? null
        : current.distance * (tracking ? 1 - fraction : 1);
    final seconds = current == null
        ? null
        : current.duration * (tracking ? 1 - fraction : 1);
    final near =
        tracking &&
        fix != null &&
        (fix!.accuracy ?? 999) < 40 &&
        destination != null &&
        fix!.point.distanceTo(destination!) < 45;
    final next = tracking ? current?.nextStep(fraction) : null;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: AppBar(
        title: const Text('رحلتك إلى الرعاية'),
        actions: [
          IconButton(
            tooltip: 'خطوات الطريق',
            onPressed: current == null ? null : showSteps,
            icon: const Icon(Icons.format_list_bulleted_rounded),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  const BrandMark(size: 27),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.facility.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: brandInk,
                          ),
                        ),
                        Text(
                          manualDestination
                              ? 'وجهة اخترتها يدويًا • لم تُحفظ في الدليل'
                              : destination == null
                              ? 'حدد نقطة الوصول للتجربة'
                              : widget.facility.coordinatesVerified
                              ? 'موقع المرفق المعتمد'
                              : 'نقطة مرجعية • راجع المدخل قبل الانطلاق',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF8793A7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(27),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: JourneyMap(
                          state: {
                            'destination': destination?.toJson(),
                            'origin': origin?.toJson(),
                            'accuracy': fix?.accuracy,
                            'routes': routes
                                .map(
                                  (r) => r.points.map((p) => p.pair).toList(),
                                )
                                .toList(),
                            'selected': selected,
                            'tracking': tracking,
                            'follow': tracking,
                            'pickMode': pickMode,
                          },
                          onPick: picked,
                          onSelect: (i) {
                            if (i >= 0 && i < routes.length) {
                              setState(() {
                                selected = i;
                                fraction = 0;
                              });
                            }
                          },
                          onTileError: () {
                            if (mounted && !tilesFailed) {
                              setState(() => tilesFailed = true);
                            }
                          },
                        ),
                      ),
                      Positioned(
                        top: 14,
                        left: 14,
                        child: Column(
                          children: [
                            _MapButton(
                              icon: Icons.my_location_rounded,
                              tooltip: 'حدد موقعي',
                              onTap: () => locate(),
                            ),
                            const SizedBox(height: 8),
                            _MapButton(
                              icon: Icons.place_outlined,
                              tooltip: 'اختر الوجهة',
                              onTap: () => choose('destination'),
                            ),
                          ],
                        ),
                      ),
                      if (pickMode != null)
                        Positioned(
                          left: 14,
                          right: 66,
                          bottom: 34,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: brandInk,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              pickMode == 'origin'
                                  ? 'اضغط على نقطة الانطلاق على الخريطة'
                                  : 'اضغط على مدخل المرفق لاختيار الوجهة',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      if (tracking && next != null)
                        Positioned(
                          top: 14,
                          left: 65,
                          right: 50,
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              near
                                  ? 'اقتربت من الوجهة • تأكد من المدخل'
                                  : next.instruction,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: brandInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: const Color(0xFFE7EDF6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          loading
                              ? 'نرسم طريقك…'
                              : near
                              ? 'اقتربت من وجهتك'
                              : tracking
                              ? 'التتبع أثناء فتح الشاشة'
                              : 'خطط لرحلة أكثر وضوحًا',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: brandInk,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (loading || locating)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (current != null)
                    Row(
                      children: [
                        Expanded(
                          child: _Metric(
                            icon: Icons.schedule_rounded,
                            value:
                                '${(seconds! / 60).ceil().clamp(1, 999)} دقيقة',
                            caption: 'مدة تقديرية دون ازدحام',
                          ),
                        ),
                        Expanded(
                          child: _Metric(
                            icon: Icons.route_outlined,
                            value: distanceText(remaining!),
                            caption: tracking
                                ? 'مسافة متبقية تقريبية'
                                : 'مسافة المسار المعروض',
                          ),
                        ),
                      ],
                    ),
                  if (routes.length > 1)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < routes.length; i++)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ChoiceChip(
                                label: Text(
                                  '${i == 0 ? 'المقترح' : 'بديل $i'} • ${(routes[i].duration / 60).ceil()} د',
                                  style: const TextStyle(fontSize: 10),
                                ),
                                selected: selected == i,
                                onSelected: (_) => setState(() {
                                  selected = i;
                                  fraction = 0;
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (current == null && !loading)
                    Text(
                      destination == null
                          ? 'اختر موقع المرفق على الخريطة، ثم حدد نقطة الانطلاق.'
                          : 'حدد موقعك أو اختر نقطة انطلاق يدويًا لعرض طريق فعلي.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8793A7),
                      ),
                    ),
                  if (fix != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'دقة القراءة: ${fix!.accuracy == null ? 'غير معروفة' : 'نحو ${fix!.accuracy!.ceil()} م'} • ${tracking ? 'GPS نشط' : 'آخر قراءة'}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF579F8C),
                        ),
                      ),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        error!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFAB7655),
                        ),
                      ),
                    ),
                  if (tilesFailed)
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Text(
                        'تعذّر تحميل بعض أجزاء الخريطة؛ تحقق من الإنترنت.',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFFAB7655),
                        ),
                      ),
                    ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () => choose('origin'),
                          icon: const Icon(Icons.trip_origin_rounded, size: 15),
                          label: const Text(
                            'نقطة الانطلاق',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () => choose('destination'),
                          icon: const Icon(Icons.flag_outlined, size: 15),
                          label: const Text(
                            'نقطة الوصول',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Text(
                    'لا تتوفر تحديثات طرق متحقق منها حاليًا • لا تشمل هذه التجربة ازدحامًا حيًا أو إغلاقات مؤكدة.',
                    style: TextStyle(fontSize: 10, color: Color(0xFF8793A7)),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'المسار: OSRM • الخريطة: OpenStreetMap',
                    style: TextStyle(fontSize: 9, color: Color(0xFF8793A7)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(22, 12, 22, 32),
        child: FilledButton.icon(
          onPressed: loading || locating
              ? null
              : tracking
              ? stop
              : destination == null
              ? () => choose('destination')
              : current != null
              ? () => locate(follow: true)
              : origin != null
              ? calculate
              : () => locate(),
          icon: Icon(
            tracking ? Icons.pause_rounded : Icons.navigation_outlined,
            size: 20,
          ),
          label: Text(
            tracking
                ? 'إنهاء التتبع'
                : destination == null
                ? 'اختر نقطة الوصول'
                : current == null
                ? 'حدد الانطلاق واعرض المسار'
                : 'ابدأ التتبع',
          ),
          style: FilledButton.styleFrom(padding: const EdgeInsets.all(17)),
        ),
      ),
    );
  }
}

String distanceText(double meters) => meters >= 1000
    ? '${(meters / 1000).toStringAsFixed(1)} كم'
    : '${meters.round()} م';

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.value,
    required this.caption,
  });
  final IconData icon;
  final String value, caption;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 17, color: brandBlue),
          const SizedBox(width: 7),
          Text(
            value,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: brandInk,
            ),
          ),
        ],
      ),
      Text(
        caption,
        style: const TextStyle(fontSize: 9, color: Color(0xFF8793A7)),
      ),
    ],
  );
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, color: brandBlue, size: 21),
    ),
  );
}
