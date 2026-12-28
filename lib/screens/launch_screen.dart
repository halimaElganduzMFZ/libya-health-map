import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/brand_mark.dart';
import 'app_shell.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});
  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion;
  bool started = false;

  @override
  void initState() {
    super.initState();
    motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final initial = !started;
    if (initial ||
        (MediaQuery.disableAnimationsOf(context) && motion.value != 1)) {
      // Do not notify animation listeners while inherited widgets are building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (MediaQuery.disableAnimationsOf(context)) {
          if (motion.value != 1) motion.value = 1;
        } else if (initial) {
          motion.forward();
        }
      });
    }
    started = true;
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  void enter() => Navigator.pushReplacement(
    context,
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => const AppShell(),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .025), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF6F8FD),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(26, 12, 26, 38),
      child: FilledButton(
        onPressed: enter,
        style: FilledButton.styleFrom(
          backgroundColor: brandBlue,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
        child: const Row(
          children: [
            Expanded(
              child: Text(
                'ابدأ رحلتك',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(width: 10),
            CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFF7394DC),
              child: Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 16, 26, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      BrandMark(size: 28),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ليبيا هيلث',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: brandInk,
                              ),
                            ),
                            Text(
                              'LIBYA HEALTH',
                              style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 2,
                                color: Color(0xFF8491AA),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: brandBlue,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'مصراتة',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8491AA),
                        ),
                      ),
                    ],
                  ),
                  Center(
                    child: SizedBox.square(
                      dimension: (constraints.maxWidth - 36)
                          .clamp(0.0, 320.0)
                          .toDouble(),
                      child: _TravellingLogo(motion: motion),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: motion,
                    builder: (context, child) {
                      final t = const Interval(
                        .35,
                        .95,
                        curve: Curves.easeOutCubic,
                      ).transform(motion.value);
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, (1 - t) * 18),
                          child: child,
                        ),
                      );
                    },
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'دليلك الصحي في مصراتة',
                          style: TextStyle(
                            color: brandBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'كل الرعاية،',
                          style: TextStyle(
                            fontSize: 36,
                            height: 1.25,
                            color: brandInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'في وجهة واحدة.',
                          style: TextStyle(
                            fontSize: 36,
                            height: 1.4,
                            color: brandBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 14),
                        Text(
                          'اكتشف المرافق والعيادات، واطّلع على مواعيد\nالأطباء قبل زيارتك. بخطوات بسيطة وواضحة.',
                          style: TextStyle(
                            color: Color(0xFF8390A7),
                            fontSize: 14,
                            height: 1.8,
                          ),
                        ),
                        SizedBox(height: 20),
                        Row(
                          children: [
                            Icon(
                              Icons.apartment_rounded,
                              size: 16,
                              color: brandBlue,
                            ),
                            SizedBox(width: 7),
                            Text(
                              'مرافق',
                              style: TextStyle(color: brandInk, fontSize: 12),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 14),
                              child: Text(
                                '•',
                                style: TextStyle(color: Color(0xFFB1BDD2)),
                              ),
                            ),
                            Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                              color: brandBlue,
                            ),
                            SizedBox(width: 7),
                            Text(
                              'أطباء',
                              style: TextStyle(color: brandInk, fontSize: 12),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 14),
                              child: Text(
                                '•',
                                style: TextStyle(color: Color(0xFFB1BDD2)),
                              ),
                            ),
                            Text(
                              'مواعيد',
                              style: TextStyle(color: brandInk, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _TravellingLogo extends StatelessWidget {
  const _TravellingLogo({required this.motion});
  final AnimationController motion;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: const ValueKey('launch-route-stage'),
    child: LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: motion,
        builder: (context, _) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final travel = const Interval(
            .06,
            .84,
            curve: Curves.easeInOutCubic,
          ).transform(motion.value);
          final arrival = const Interval(
            .84,
            1,
            curve: Curves.easeInOutCubic,
          ).transform(motion.value);
          final metric = launchRoute(size).computeMetrics().first;
          final point = metric
              .getTangentForOffset(metric.length * travel)!
              .position;
          final logoSize = 62.0 * (1 - arrival * .45);
          final hop = math.sin(travel * math.pi * 12) * 2.5 * (1 - arrival);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: BrandRoutePainter(travel)),
              ),
              Positioned(
                left: point.dx - logoSize / 2,
                top: point.dy - logoSize * 1.12 - hop,
                child: Semantics(
                  label: 'شعار متحرك على المسار، اضغط لإعادة الحركة',
                  button: true,
                  child: GestureDetector(
                    onTap: () {
                      if (!MediaQuery.disableAnimationsOf(context)) {
                        motion.forward(from: 0);
                      }
                    },
                    child: Transform.rotate(
                      angle:
                          math.sin(travel * math.pi * 12) *
                          .045 *
                          (1 - arrival),
                      child: BrandMark(
                        key: const ValueKey('launch-moving-mark'),
                        size: logoSize,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: size.width * .06,
                top: size.height * .88,
                child: const Text(
                  'من اختيارك',
                  style: TextStyle(fontSize: 10, color: Color(0xFF94A1B9)),
                ),
              ),
              Positioned(
                left: size.width * .49,
                top: size.height * .31,
                child: Opacity(
                  opacity: arrival,
                  child: const Text(
                    'إلى وجهتك',
                    style: TextStyle(
                      fontSize: 11,
                      color: brandBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 24,
                child: Opacity(
                  opacity: arrival,
                  child: const _FloatingLabel(
                    icon: Icons.calendar_month_outlined,
                    title: 'مواعيد أوضح',
                    subtitle: 'صباحًا، مساءً، ليلًا',
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 10,
                child: Opacity(
                  opacity: arrival,
                  child: const _FloatingLabel(
                    icon: Icons.location_on_outlined,
                    title: 'رعاية أقرب',
                    subtitle: 'اكتشف مرافق مدينتك',
                    mint: true,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _FloatingLabel extends StatelessWidget {
  const _FloatingLabel({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.mint = false,
  });
  final IconData icon;
  final String title, subtitle;
  final bool mint;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      boxShadow: [
        BoxShadow(
          color: brandInk.withValues(alpha: .07),
          blurRadius: 24,
          offset: const Offset(0, 9),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: mint ? const Color(0xFFE9F6F0) : const Color(0xFFEEF2FD),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 21,
            color: mint ? const Color(0xFF60A692) : brandBlue,
          ),
        ),
        const SizedBox(width: 9),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: brandInk,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFF95A0B3), fontSize: 9),
            ),
          ],
        ),
      ],
    ),
  );
}
