import 'package:flutter/material.dart';

import '../data/directory.dart';
import '../data/doctor_schedule.dart';
import '../data/example_doctor_profile.dart';
import '../screens/appointment_form_screen.dart';
import 'brand_mark.dart';
import 'schedule_calendar.dart';

class DoctorAppointmentCard extends StatelessWidget {
  const DoctorAppointmentCard({
    super.key,
    required this.shift,
    required this.facility,
  });
  final DoctorShift shift;
  final Facility facility;

  void showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF6F8FD),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .92,
      ),
      builder: (context) => SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'تفاصيل الطبيب',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: brandInk,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _PinnedNote(shift: shift, expanded: true),
                    if ((shift.qualifications?.isNotEmpty ?? false) ||
                        (shift.biography?.isNotEmpty ?? false)) ...[
                      const SizedBox(height: 18),
                      _DetailRow(
                        icon: Icons.school_outlined,
                        title: 'بيانات الطبيب من المرفق',
                        subtitle: [shift.qualifications, shift.biography]
                            .whereType<String>()
                            .where((s) => s.isNotEmpty)
                            .join('\n'),
                      ),
                    ] else if (const bool.fromEnvironment(
                      'SHOW_EXAMPLE_PROFILES',
                      defaultValue: true,
                    )) ...[
                      const SizedBox(height: 18),
                      _ExampleProfile(
                        name: shift.name,
                        specialty: shift.specialty,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _DetailRow(
                      icon: Icons.location_on_outlined,
                      title: facility.name,
                      subtitle: facility.address,
                    ),
                    const SizedBox(height: 16),
                    _DetailRow(
                      icon: Icons.calendar_today_outlined,
                      title: '${shift.date.day} ${monthTitle(shift.date)}',
                      subtitle:
                          '${shift.periodTitle}${shift.clinicNumber == null ? '' : ' • عيادة ${shift.clinicNumber}'}',
                    ),
                    const SizedBox(height: 16),
                    _DetailRow(
                      icon: Icons.schedule_rounded,
                      title: shift.timeLabel,
                      subtitle: shift.startMinutes == null
                          ? 'الفترة منشورة دون ساعة بداية أو انتهاء'
                          : shift.endMinutes == null
                          ? 'وقت الانتهاء غير مذكور في الإعلان'
                          : shift.overnight
                          ? 'تنتهي في اليوم التالي'
                          : 'وقت تواجد الطبيب في العيادة',
                      ltr: shift.endMinutes != null,
                    ),
                    if (shift.sourceNote != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        shift.sourceNote!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF927B47),
                        ),
                      ),
                      Text(
                        'للتأكد من الحضور: \u2066${facility.phone ?? 'رقم غير متوفر'}\u2069',
                        style: TextStyle(fontSize: 12, color: brandBlue),
                      ),
                    ],
                    if (DirectoryRepository.demo &&
                        shift.sourceNote == null) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'بيانات توضيحية: الاسم والموعد افتراضيان لتجربة التصميم، وليسا موعدًا مؤكدًا للزيارة.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF927B47),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
              child: SizedBox(
                width: double.infinity,
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () =>
                            requestDoctorAppointment(context, facility, shift),
                        icon: const Icon(
                          Icons.event_available_outlined,
                          size: 18,
                        ),
                        label: const Text('طلب موعد'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('العودة إلى الجدول'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () => showDetails(context),
        borderRadius: BorderRadius.circular(22),
        child: _PinnedNote(shift: shift),
      ),
    ),
  );
}

class _PinnedNote extends StatelessWidget {
  const _PinnedNote({required this.shift, this.expanded = false});
  final DoctorShift shift;
  final bool expanded;

  Color get accent => switch (shift.period) {
    ShiftPeriod.morning => const Color(0xFF579F8C),
    ShiftPeriod.midday || ShiftPeriod.evening => const Color(0xFFB28C4B),
    ShiftPeriod.night => const Color(0xFF8176BA),
    ShiftPeriod.emergency => const Color(0xFFB77B6A),
  };

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: expanded ? Colors.white : null,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFE7ECF5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.description_outlined, color: accent, size: 16),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'بطاقة الطبيب',
                style: TextStyle(fontSize: 11, color: Color(0xFF8A97AF)),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                shift.period.label,
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 17),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _DoctorMonogram(name: shift.name, accent: accent),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shift.name,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: brandInk,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    shift.clinicName ?? 'التخصص: ${shift.specialty}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8492AB),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FC),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.schedule_rounded, size: 18, color: accent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  shift.timeLabel,
                  textDirection: shift.endMinutes == null
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  textAlign: TextAlign.start,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
              ),
              if (shift.clinicNumber != null)
                Text(
                  'عيادة ${shift.clinicNumber}',
                  style: TextStyle(fontSize: 11, color: accent),
                ),
            ],
          ),
        ),
        if (shift.overnight)
          const Padding(
            padding: EdgeInsets.only(top: 7),
            child: Text(
              'تنتهي في اليوم التالي',
              style: TextStyle(fontSize: 11, color: Color(0xFF8176BA)),
            ),
          ),
        if (!expanded) ...[
          const SizedBox(height: 15),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'عرض تفاصيل الطبيب',
                  style: TextStyle(
                    fontSize: 12,
                    color: brandBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                width: 29,
                height: 29,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FD),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  textDirection: TextDirection.ltr,
                  size: 16,
                  color: brandBlue,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _DoctorMonogram extends StatelessWidget {
  const _DoctorMonogram({required this.name, required this.accent});
  final String name;
  final Color accent;
  @override
  Widget build(BuildContext context) {
    final words = name
        .replaceAll(RegExp(r'أ\.د\.|د\.'), '')
        .trim()
        .split(RegExp(r'\s+'));
    final letters = words
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.characters.first)
        .join(' ');
    return SizedBox(
      width: 58,
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -.10,
            child: Container(
              width: 53,
              height: 55,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          Container(
            width: 53,
            height: 55,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Text(
              letters,
              style: TextStyle(
                color: accent,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Transform.rotate(
              angle: -.4,
              child: const Icon(
                Icons.push_pin_rounded,
                size: 15,
                color: Color(0xFF8C9FBC),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExampleProfile extends StatelessWidget {
  const _ExampleProfile({required this.name, required this.specialty});
  final String name, specialty;
  @override
  Widget build(BuildContext context) {
    final profile = ExampleDoctorProfile(name, specialty);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF4F2),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ملف مهني تجريبي • للعرض فقط',
            style: TextStyle(
              color: Color(0xFF579F8C),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            'نبذة واهتمامات مهنية',
            style: const TextStyle(
              color: brandInk,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            profile.approach,
            style: TextStyle(fontSize: 12, color: Color(0xFF7A8D8C)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _ExampleFact(
                value: '${profile.experience} سنوات',
                label: 'خبرة افتراضية',
              ),
              _ExampleFact(
                value: '${profile.consultationMinutes} دقيقة',
                label: 'مدة زيارة افتراضية',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'المؤهلات والتدريب • أمثلة',
            style: TextStyle(fontWeight: FontWeight.w700, color: brandInk),
          ),
          const SizedBox(height: 9),
          for (final qualification in profile.qualifications)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.school_outlined,
                    size: 18,
                    color: Color(0xFF579F8C),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      qualification,
                      style: const TextStyle(fontSize: 12, color: brandInk),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'مجالات الاهتمام • أمثلة',
            style: TextStyle(fontWeight: FontWeight.w700, color: brandInk),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 7,
            children: [
              for (final interest in profile.interests)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    interest,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF579F8C),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _ExampleFact(
            value: profile.languages.join(' • '),
            label: 'لغات افتراضية',
          ),
          const SizedBox(height: 16),
          const Text(
            'النبذة والمؤهلات والخبرة واللغات في هذا القسم بيانات افتراضية لتجربة الواجهة، وليست معلومات موثقة عن الطبيب المعروض.',
            style: TextStyle(fontSize: 10, color: Color(0xFF7A8D8C)),
          ),
        ],
      ),
    );
  }
}

class _ExampleFact extends StatelessWidget {
  const _ExampleFact({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: brandInk,
        ),
      ),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: Color(0xFF7A8D8C)),
      ),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.ltr = false,
  });
  final IconData icon;
  final String title, subtitle;
  final bool ltr;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 21, color: brandBlue),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              textDirection: ltr ? TextDirection.ltr : null,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: brandInk,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF7F8DA5)),
            ),
          ],
        ),
      ),
    ],
  );
}
