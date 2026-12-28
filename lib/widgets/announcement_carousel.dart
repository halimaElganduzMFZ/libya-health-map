import 'dart:async';

import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/directory.dart';
import '../screens/schedule_screen.dart';
import 'brand_mark.dart';

final announcementsRevision = ValueNotifier<int>(0);

class AnnouncementCarousel extends StatefulWidget {
  const AnnouncementCarousel({super.key, this.facilityId, this.previewItems});
  final int? facilityId;
  final List<Map<String, dynamic>>? previewItems;
  @override
  State<AnnouncementCarousel> createState() => _AnnouncementCarouselState();
}

class _AnnouncementCarouselState extends State<AnnouncementCarousel>
    with WidgetsBindingObserver {
  final controller = PageController(viewportFraction: .94);
  List<Map<String, dynamic>> items = [];
  Timer? timer;
  int index = 0, generation = 0;
  bool paused = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    announcementsRevision.addListener(load);
    load();
  }

  Future<void> load() async {
    final version = ++generation;
    if (widget.previewItems != null) {
      items = widget.previewItems!;
      return;
    }
    if (DirectoryRepository.demo) return;
    try {
      final rows = await AuthController.httpTransport(
        'GET',
        widget.facilityId == null
            ? '/announcements'
            : '/facilities/${widget.facilityId}/announcements',
        null,
        null,
      ) as List;
      if (!mounted || generation != version) return;
      setState(() {
        items = rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
        index = 0;
      });
      if (controller.hasClients) controller.jumpToPage(0);
      restart();
    } catch (_) {
      /* Optional banners never block the facility directory. */
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    restart();
  }

  void restart() {
    timer?.cancel();
    if (items.length < 2 || paused || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted &&
          controller.hasClients &&
          TickerMode.valuesOf(context).enabled) {
        controller.animateToPage(
          (index + 1) % items.length,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    paused = state != AppLifecycleState.resumed;
    if (paused) {
      timer?.cancel();
    } else {
      restart();
    }
  }

  @override
  void dispose() {
    generation++;
    timer?.cancel();
    controller.dispose();
    announcementsRevision.removeListener(load);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void details(Map<String, dynamic> item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item['facility_name'] as String? ?? 'إعلان المرفق',
                style: const TextStyle(color: brandBlue, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Text(
                item['title'] as String,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 15),
              Text(item['body'] as String, style: const TextStyle(height: 1.8)),
              const SizedBox(height: 15),
              Text(
                'حتى ${item['ends_on']}',
                style: const TextStyle(color: Color(0xFF8793A7), fontSize: 12),
              ),
              if (widget.facilityId == null && item['facility_id'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      try {
                        final facility = await DirectoryRepository().load();
                        if (!mounted) return;
                        final selected = facility
                            .where(
                              (f) =>
                                  f.id == (item['facility_id'] as num).toInt(),
                            )
                            .firstOrNull;
                        if (selected != null && mounted) {
                          Navigator.push(
                            this.context,
                            MaterialPageRoute<void>(
                              builder: (_) => VisitScreen(
                                facility: selected,
                                specialty: 'الكل',
                              ),
                            ),
                          );
                        }
                      } catch (_) {}
                    },
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('عرض المرفق وجدول الأطباء'),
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
    if (items.isEmpty) return const SizedBox.shrink();
    final height = MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? 240.0
        : 190.0;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 18),
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: PageView.builder(
              controller: controller,
              itemCount: items.length,
              onPageChanged: (v) => setState(() => index = v),
              itemBuilder: (context, i) {
                final item = items[i], absent = item['kind'] == 'doctor_absent';
                final colors = absent
                    ? [const Color(0xFF9F6376), const Color(0xFF6D567D)]
                    : [const Color(0xFF5279CF), const Color(0xFF438D96)];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Semantics(
                    label: 'إعلان ${i + 1} من ${items.length}',
                    button: true,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(26),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => details(item),
                        child: Ink(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: colors,
                            ),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                left: -22,
                                bottom: -30,
                                child: Container(
                                  width: 150,
                                  height: 150,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0x16FFFFFF),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 16,
                                top: 30,
                                child: Opacity(
                                  opacity: .18,
                                  child: Icon(
                                    absent
                                        ? Icons.event_busy_rounded
                                        : Icons.calendar_month_rounded,
                                    color: Colors.white,
                                    size: 100,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0x26FFFFFF),
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                          ),
                                          child: Text(
                                            absent
                                                ? 'تنبيه المرفق'
                                                : item['kind'] ==
                                                      'visiting_doctor'
                                                ? 'طبيب زائر'
                                                : 'جديد المرفق',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        const Icon(
                                          Icons.campaign_outlined,
                                          size: 22,
                                          color: Colors.white,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      item['title'] as String,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 23,
                                        fontWeight: FontWeight.w700,
                                        height: 1.2,
                                      ),
                                    ),
                                    const Spacer(),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item['facility_name'] as String? ??
                                                'إعلان من إدارة المرفق',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        const Text(
                                          'التفاصيل',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Icon(
                                          Icons.arrow_back_rounded,
                                          size: 16,
                                          color: Colors.white,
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
                );
              },
            ),
          ),
          if (items.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < items.length; i++)
                    Semantics(
                      label: 'الإعلان ${i + 1}',
                      selected: i == index,
                      child: GestureDetector(
                        onTap: () => controller.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            height: 6,
                            width: i == index ? 22 : 6,
                            decoration: BoxDecoration(
                              color: i == index
                                  ? brandBlue
                                  : const Color(0xFFD6DEEC),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
