enum ShiftPeriod {
  morning('صباحي', 'الفترة الصباحية'),
  midday('ظهيرة', 'الظهيرة + المسائية'),
  evening('مسائي', 'الفترة المسائية'),
  night('ليلي', 'الفترة الليلية'),
  emergency('طوارئ', 'أطباء الطوارئ');

  const ShiftPeriod(this.label, this.heading);
  final String label, heading;
}

class DoctorShift {
  const DoctorShift({
    required this.name,
    required this.specialty,
    required this.date,
    required this.period,
    required this.startMinutes,
    this.endMinutes,
    this.clinicNumber,
    this.sourceNote,
    this.clinicName,
    this.periodName,
    this.id,
    this.qualifications,
    this.biography,
    this.maxCases,
  });
  final String name, specialty;
  final DateTime date;
  final ShiftPeriod period;
  final int? startMinutes;
  final int? endMinutes, clinicNumber;
  final String? sourceNote, clinicName, periodName;
  final int? id, maxCases;
  final String? qualifications, biography;
  factory DoctorShift.fromJson(Map<String, dynamic> json) => DoctorShift(
    id: (json['id'] as num?)?.toInt(),
    maxCases: (json['max_cases'] as num?)?.toInt(),
    qualifications: json['qualifications'] as String?,
    biography: json['biography'] as String?,
    name: json['doctor_name'] as String,
    specialty: json['specialty'] as String,
    date: DateTime.parse(
      (json['requested_date'] ?? json['schedule_date']) as String,
    ),
    period: ShiftPeriod.values.byName(json['period'] as String),
    startMinutes: (json['start_minutes'] as num?)?.toInt(),
    endMinutes: (json['end_minutes'] as num?)?.toInt(),
    clinicNumber: (json['clinic_number'] as num?)?.toInt(),
    clinicName: json['clinic_name'] as String?,
    periodName: json['period_name'] as String?,
    sourceNote: json['source_note'] as String?,
  );
  String get periodTitle => periodName ?? period.heading;
  bool get overnight =>
      startMinutes != null &&
      endMinutes != null &&
      endMinutes! <= startMinutes!;
  DateTime? get endsAt => endMinutes == null
      ? null
      : DateTime(
          date.year,
          date.month,
          date.day + (overnight ? 1 : 0),
          endMinutes! ~/ 60,
          endMinutes! % 60,
        );
  String get start => startMinutes == null ? 'غير محدد' : clock(startMinutes!);
  String get end => endMinutes == null ? 'غير محدد' : clock(endMinutes!);
  String get timeLabel => startMinutes == null
      ? 'الساعات غير مذكورة'
      : endMinutes == null
      ? 'من $start'
      : '$start — $end';
  static String clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Date-specific design fixtures only. Never used when DEMO_MODE is false.
const demoDoctorNames = [
  'د. أحمد محمد سالم',
  'د. مريم علي حسن',
  'د. يوسف خالد عمر',
  'د. سارة محمود صالح',
];

List<DoctorShift> demoSchedule(List<String> specialties, DateTime today) => [
  for (var offset = 0; offset < 14; offset++)
    for (var index = 0; index < specialties.length; index++)
      if (specialties[index] != 'المختبرات الطبية') ...[
        if ((offset + index) % 3 != 2)
          DoctorShift(
            name: demoDoctorNames[index % demoDoctorNames.length],
            specialty: specialties[index],
            date: DateTime(today.year, today.month, today.day + offset),
            period: ShiftPeriod.morning,
            startMinutes: 9 * 60 + (index % 2) * 30,
            endMinutes: 13 * 60,
          ),
        if ((offset + index) % 2 == 0)
          DoctorShift(
            name: demoDoctorNames[(index + 1) % demoDoctorNames.length],
            specialty: specialties[index],
            date: DateTime(today.year, today.month, today.day + offset),
            period: ShiftPeriod.evening,
            startMinutes: 16 * 60,
            endMinutes: 20 * 60,
          ),
        if (index % 3 == 0 && offset % 2 == 0)
          DoctorShift(
            name: demoDoctorNames[(index + 2) % demoDoctorNames.length],
            specialty: specialties[index],
            date: DateTime(today.year, today.month, today.day + offset),
            period: ShiftPeriod.night,
            startMinutes: 22 * 60,
            endMinutes: 2 * 60,
          ),
      ],
];
