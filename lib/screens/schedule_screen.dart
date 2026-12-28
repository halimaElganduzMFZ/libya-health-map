import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/directory.dart';
import '../data/doctor_schedule.dart';
import '../data/al_basar_schedule.dart';
import '../data/al_hikma_schedule.dart';
import '../data/hakim_schedule.dart';
import '../data/schedule_repository.dart';
import '../widgets/brand_mark.dart';
import '../widgets/schedule_calendar.dart';
import '../widgets/doctor_card.dart';
import '../widgets/pagination.dart';
import '../widgets/announcement_carousel.dart';
import 'visit_screen.dart';

class VisitScreen extends StatefulWidget {
  const VisitScreen({
    super.key,
    required this.facility,
    required this.specialty,
    this.initialDoctor,
    this.initialDate,
  });
  final Facility facility;
  final String specialty;
  final String? initialDoctor;
  final DateTime? initialDate;
  @override
  State<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends State<VisitScreen> {
  late String clinic;
  late DateTime selectedDate;
  bool get imported => widget.facility.sourceSummary != null;
  bool get basar => imported && widget.facility.id == alBasarFacility.id;
  List<DoctorShift> remoteShifts = [];
  bool loading = false, failed = false;
  int requestId = 0;
  String? doctor;
  List<DoctorShift> get shifts => !widget.facility.hasDoctorSchedule
      ? []
      : !DirectoryRepository.demo
      ? remoteShifts
      : basar
      ? alBasarSchedule(selectedDate)
      : imported && widget.facility.id == alHikmaFacility.id
      ? alHikmaSchedule()
      : imported && widget.facility.id == hakimFacility.id
      ? hakimSchedule()
      : imported
      ? []
      : DirectoryRepository.demo
      ? demoSchedule(
          widget.facility.specialties,
          DateUtils.dateOnly(DateTime.now()),
        )
      : [];
  ShiftPeriod? period;

  @override
  void initState() {
    super.initState();
    clinic = widget.facility.specialties.contains(widget.specialty)
        ? widget.specialty
        : 'الكل';
    selectedDate = DateUtils.dateOnly(widget.initialDate ?? DateTime.now());
    doctor = widget.initialDoctor;
    fetchSchedule();
  }

  Future<void> fetchSchedule() async {
    if (DirectoryRepository.demo || !widget.facility.hasDoctorSchedule) return;
    final token = ++requestId;
    setState(() {
      loading = true;
      failed = false;
      remoteShifts = [];
    });
    try {
      final rows = await ScheduleRepository().load(
        widget.facility.id,
        selectedDate,
      );
      if (!mounted || token != requestId) return;
      setState(() {
        remoteShifts = rows;
        loading = false;
      });
    } catch (_) {
      if (!mounted || token != requestId) return;
      setState(() {
        loading = false;
        failed = true;
      });
    }
  }

  void selectDate(DateTime date) {
    setState(() => selectedDate = DateUtils.dateOnly(date));
    fetchSchedule();
  }

  Future<void> copyContact(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم النسخ')));
  }

  @override
  Widget build(BuildContext context) {
    final lab =
        widget.facility.specialties.length == 1 &&
        widget.facility.specialties.single == 'المختبرات الطبية';
    final clinicShifts = shifts
        .where(
          (s) =>
              clinic == 'الكل' ||
              s.specialty == clinic ||
              s.clinicName == clinic,
        )
        .toList();
    final visible = clinicShifts
        .where(
          (s) =>
              sameDay(s.date, selectedDate) &&
              (doctor == null || s.name == doctor) &&
              (period == null || s.period == period),
        )
        .toList();
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'رجوع',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(
            Icons.arrow_forward_rounded,
            textDirection: TextDirection.ltr,
          ),
        ),
        title: Text(
          !widget.facility.hasDoctorSchedule
              ? 'خدمات المركز'
              : lab
              ? 'خدمات المختبر'
              : 'جدول العيادات',
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(22, 10, 22, 32),
        child: FilledButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => RoutePreviewScreen(facility: widget.facility),
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: brandBlue,
            padding: const EdgeInsets.all(17),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          icon: const Icon(Icons.route_outlined, size: 20),
          label: const Text(
            'عرض الوجهة والمسار',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          AnnouncementCarousel(facilityId: widget.facility.id),
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDF2FE),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: const BrandMark(size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.facility.name,
                        style: const TextStyle(
                          color: brandInk,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.facility.address,
                        style: const TextStyle(
                          color: Color(0xFF8D99AE),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (imported) ...[
            Text(
              widget.facility.hours,
              style: const TextStyle(fontSize: 12, color: brandInk),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final phone in [
                  if (widget.facility.phone != null) widget.facility.phone!,
                  ...widget.facility.otherPhones,
                ])
                  TextButton.icon(
                    icon: const Icon(Icons.copy_outlined, size: 16),
                    label: Text(phone, textDirection: TextDirection.ltr),
                    onPressed: () => copyContact(phone),
                  ),
                if (widget.facility.mapsUrl != null)
                  TextButton.icon(
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('نسخ رابط الموقع'),
                    onPressed: () => copyContact(widget.facility.mapsUrl!),
                  ),
              ],
            ),
            if (widget.facility.email != null)
              TextButton.icon(
                icon: const Icon(Icons.alternate_email, size: 16),
                label: const Text('نسخ البريد الإلكتروني'),
                onPressed: () => copyContact(widget.facility.email!),
              ),
            if (widget.facility.email != null)
              SelectableText(
                widget.facility.email!,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 12, color: brandBlue),
              ),
            const SizedBox(height: 12),
            Text(
              widget.facility.sourceSummary!,
              style: const TextStyle(fontSize: 11, color: Color(0xFF927B47)),
            ),
            const SizedBox(height: 18),
          ],
          if (!widget.facility.hasDoctorSchedule) ...[
            const Text(
              'خدمات المركز',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: brandInk,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.facility.description,
              style: const TextStyle(fontSize: 13, color: Color(0xFF7F8DA5)),
            ),
            const SizedBox(height: 18),
            for (final service in widget.facility.services)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE5EBF6)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.spa_outlined, color: brandBlue, size: 23),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        service,
                        style: const TextStyle(
                          color: brandInk,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            const Text(
              'مواعيد الجلسات والمعالجين',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: brandInk,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'لا توجد بيانات منشورة عن المعالجين أو جدول الجلسات. اتصل بالمركز لمعرفة الأوقات المتاحة والحجز.',
              style: TextStyle(fontSize: 13, color: Color(0xFF7F8DA5)),
            ),
          ] else if (lab) ...[
            const Text(
              'خدمات وتحاليل المختبر',
              style: TextStyle(
                color: brandInk,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 15),
            const Text(
              'ستظهر أنواع التحاليل وأوقات استقبال العينات بعد اعتماد بيانات المختبر.',
            ),
          ] else ...[
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'اختر موعد زيارتك',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: brandInk,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => selectDate(DateTime.now()),
                  child: const Text('اليوم'),
                ),
              ],
            ),
            const Text(
              'تعرّف على العيادات ومواعيد الأطباء',
              style: TextStyle(color: Color(0xFF8D99AE), fontSize: 12),
            ),
            const SizedBox(height: 14),
            ScheduleCalendar(
              selected: selectedDate,
              dates: clinicShifts.map((s) => s.date).toList(),
              onChanged: selectDate,
            ),
            const SizedBox(height: 23),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tune_rounded, size: 18, color: brandBlue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: clinic,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: brandBlue,
                        ),
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 14,
                          color: brandInk,
                          fontWeight: FontWeight.w500,
                        ),
                        items: [
                          for (final s in {
                            'الكل',
                            ...widget.facility.specialties,
                            ...shifts.map((s) => s.clinicName).nonNulls,
                          })
                            DropdownMenuItem(
                              value: s,
                              child: Text(
                                s == 'الكل'
                                    ? 'كل العيادات'
                                    : s.startsWith('عيادة')
                                    ? s
                                    : 'عيادة $s',
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => clinic = value);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0FA),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  for (final p in <ShiftPeriod?>[
                    null,
                    ...ShiftPeriod.values.where(
                      (p) =>
                          (p != ShiftPeriod.midday &&
                              p != ShiftPeriod.emergency) ||
                          shifts.any((s) => s.period == p),
                    ),
                  ])
                    Expanded(
                      child: Semantics(
                        selected: period == p,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setState(() => period = p),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: period == p
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              p?.label ?? 'الكل',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: period == p
                                    ? brandBlue
                                    : const Color(0xFF8D99AE),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    basar && !sameDay(selectedDate, DateTime(2026, 10, 18))
                        ? 'النمط الأسبوعي للعيادات'
                        : 'مواعيد العيادات',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: brandInk,
                    ),
                  ),
                ),
                if (DirectoryRepository.demo)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5EEDB),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      imported ? 'من إعلان المرفق' : 'جدول تجريبي',
                      style: TextStyle(fontSize: 10, color: Color(0xFF9B8041)),
                    ),
                  ),
              ],
            ),
            if (DirectoryRepository.demo && !imported)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'الأسماء والمواعيد للتصميم فقط، وغير معتمدة للزيارة.',
                  style: TextStyle(fontSize: 10, color: Color(0xFF97A2B4)),
                ),
              ),
            const SizedBox(height: 15),
            if (doctor != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: InputChip(
                  label: Text(doctor!),
                  onDeleted: () => setState(() => doctor = null),
                ),
              ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (failed)
              Column(
                children: [
                  const Text('تعذّر تحميل جدول هذا اليوم'),
                  TextButton(
                    onPressed: fetchSchedule,
                    child: const Text('إعادة تحميل الجدول'),
                  ),
                ],
              ),
            if (!loading && !failed && visible.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_busy_outlined,
                      size: 34,
                      color: Color(0xFF95A3BC),
                    ),
                    SizedBox(height: 12),
                    Text(
                      imported
                          ? 'لا تتوفر تفاصيل منشورة لهذا الاختيار'
                          : 'لا توجد مواعيد معروضة لهذا الاختيار',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: brandInk),
                    ),
                    Text(
                      'جرّب يومًا أو فترة أو عيادة أخرى.',
                      style: TextStyle(color: Color(0xFF95A3BC), fontSize: 12),
                    ),
                  ],
                ),
              ),
            for (final p in ShiftPeriod.values)
              if (visible.any((s) => s.period == p)) ...[
                _PeriodHeading(
                  period: p,
                  title:
                      widget.facility.id == hakimFacility.id &&
                          p == ShiftPeriod.midday
                      ? 'الفترة الظهرية'
                      : null,
                  count: visible.where((s) => s.period == p).length,
                ),
                const SizedBox(height: 13),
                PagedItems<DoctorShift>(
                  items: visible.where((s) => s.period == p).toList(),
                  identity: visible
                      .where((s) => s.period == p)
                      .map((s) => '${s.name}/${s.date}')
                      .join(','),
                  builder: (context, shift, index) => DoctorAppointmentCard(
                    shift: shift,
                    facility: widget.facility,
                  ),
                ),
                const SizedBox(height: 7),
              ],
          ],
        ],
      ),
    );
  }
}

Color periodColor(ShiftPeriod period) => switch (period) {
  ShiftPeriod.morning => const Color(0xFF63A994),
  ShiftPeriod.midday => const Color(0xFFB79A57),
  ShiftPeriod.evening => const Color(0xFFC6A25B),
  ShiftPeriod.night => const Color(0xFF8781C9),
  ShiftPeriod.emergency => const Color(0xFFB57D67),
};
IconData periodIcon(ShiftPeriod period) => switch (period) {
  ShiftPeriod.morning => Icons.wb_sunny_outlined,
  ShiftPeriod.midday => Icons.light_mode_outlined,
  ShiftPeriod.evening => Icons.wb_twilight_rounded,
  ShiftPeriod.night => Icons.nightlight_round,
  ShiftPeriod.emergency => Icons.support_agent_rounded,
};

class _PeriodHeading extends StatelessWidget {
  const _PeriodHeading({required this.period, required this.count, this.title});
  final ShiftPeriod period;
  final int count;
  final String? title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(periodIcon(period), color: periodColor(period), size: 18),
      const SizedBox(width: 8),
      Text(
        title ?? period.heading,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: brandInk,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: Container(height: 1, color: const Color(0xFFE1E7F1))),
      const SizedBox(width: 8),
      Text(
        '$count موعد',
        style: const TextStyle(fontSize: 10, color: Color(0xFF8D99AE)),
      ),
    ],
  );
}
