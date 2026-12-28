import 'directory.dart';
import 'doctor_schedule.dart';

class ScheduleRepository {
  Future<List<DoctorShift>> load(int facilityId, DateTime date) async {
    final day =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final json = await DirectoryRepository.getJson(
      '/facilities/$facilityId/schedule?date=$day',
    );
    return (json['data'] as List)
        .map((row) => DoctorShift.fromJson(row as Map<String, dynamic>))
        .toList();
  }
}
