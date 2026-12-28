import 'directory.dart';
import 'doctor_schedule.dart';
import 'al_basar_schedule.dart';
import 'al_hikma_schedule.dart';
import 'hakim_schedule.dart';

String normalizeArabic(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670ـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();
bool matchesWords(String text, String query) {
  final haystack = normalizeArabic(text);
  return normalizeArabic(query)
      .split(' ')
      .where((word) => word.isNotEmpty)
      .every(haystack.contains);
}

bool matchesSpecialty(Facility facility, String specialty) =>
    specialty == 'الكل' ||
    (specialty == 'مصحات بكافة التخصصات'
        ? facility.isMultispecialty
        : facility.specialties.contains(specialty));

class DoctorSearchEntry {
  const DoctorSearchEntry(
    this.facilityId,
    this.name,
    this.specialty,
    this.lastDate,
  );
  final int facilityId;
  final String name, specialty;
  final DateTime? lastDate;
  factory DoctorSearchEntry.fromJson(Map<String, dynamic> json) =>
      DoctorSearchEntry(
        (json['facility_id'] as num).toInt(),
        json['doctor_name'] as String,
        json['specialty'] as String,
        json['last_date'] == null
            ? null
            : DateTime.parse(json['last_date'] as String),
      );
}

class DoctorSearchRepository {
  Future<List<DoctorSearchEntry>> load() async {
    if (!DirectoryRepository.demo) {
      final json = await DirectoryRepository.getJson('/doctors');
      return (json['data'] as List)
          .map((row) => DoctorSearchEntry.fromJson(row as Map<String, dynamic>))
          .toList();
    }
    final result = <String, DoctorSearchEntry>{};
    void add(
      int facilityId,
      Iterable<DoctorShift> shifts, {
      bool weekly = false,
    }) {
      for (final shift in shifts) {
        final key = '$facilityId|${shift.name}|${shift.specialty}';
        final previous = result[key];
        if (previous == null ||
            (!weekly &&
                (previous.lastDate == null ||
                    shift.date.isAfter(previous.lastDate!)))) {
          result[key] = DoctorSearchEntry(
            facilityId,
            shift.name,
            shift.specialty,
            weekly ? null : shift.date,
          );
        }
      }
    }

    add(alHikmaFacility.id, alHikmaSchedule());
    add(hakimFacility.id, hakimSchedule());
    add(alBasarFacility.id, alBasarSchedule(DateTime.now()), weekly: true);
    for (final facility in demoFacilities.where((f) => f.id < 1000)) {
      add(facility.id, demoSchedule(facility.specialties, DateTime.now()));
    }
    return result.values.toList();
  }
}

class FacilitySearchFilter {
  const FacilitySearchFilter({
    this.query = '',
    this.address = '',
    this.doctor = '',
    this.specialty = 'الكل',
    this.type = 'الكل',
    this.facilityId,
    this.savedOnly = false,
    this.withSchedule = false,
  });
  final String query, address, doctor, specialty, type;
  final int? facilityId;
  final bool savedOnly, withSchedule;
  bool matches(
    Facility f,
    List<DoctorSearchEntry> doctors,
    Set<int> favorites,
  ) {
    if (!matchesSpecialty(f, specialty) ||
        (type != 'الكل' && type != f.type) ||
        (facilityId != null && facilityId != f.id) ||
        (savedOnly && !favorites.contains(f.id)) ||
        (withSchedule && !doctors.any((d) => d.facilityId == f.id)) ||
        !matchesWords(f.address, address)) {
      return false;
    }
    final names = doctors.where((d) => d.facilityId == f.id);
    if (doctor.trim().isNotEmpty &&
        !names.any(
          (d) =>
              matchesWords(d.name, doctor) &&
              (specialty == 'الكل' ||
                  specialty == 'مصحات بكافة التخصصات' ||
                  d.specialty == specialty),
        )) {
      return false;
    }
    return matchesWords(
      '${f.name} ${f.type} ${f.address} ${f.specialties.join(' ')} ${names.map((d) => d.name).join(' ')}',
      query,
    );
  }
}
