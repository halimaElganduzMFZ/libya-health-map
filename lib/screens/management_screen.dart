import 'package:flutter/material.dart';

import '../data/account.dart';
import '../widgets/brand_mark.dart';
import '../widgets/announcement_carousel.dart';
import '../widgets/management_calendar.dart';
import '../widgets/management_workspace.dart';
import '../widgets/shift_editor.dart';
import '../widgets/entity_editor.dart';
import '../widgets/management_statistics.dart';
import '../widgets/facility_profile_panel.dart';
import '../widgets/pagination.dart';

int asInt(dynamic value) => int.parse('$value');
int parseMinutes(String value) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value);
  if (m == null) throw const FormatException();
  final h = int.parse(m[1]!), n = int.parse(m[2]!);
  if (h > 23 || n > 59) throw const FormatException();
  return h * 60 + n;
}

int parseFee(String value) {
  if (!RegExp(r'^\d+(?:\.\d{1,3})?$').hasMatch(value)) {
    throw const FormatException();
  }
  final p = value.split('.');
  return int.parse(p[0]) * 1000 +
      (p.length == 1 ? 0 : int.parse(p[1].padRight(3, '0')));
}

class ManagementScreen extends StatefulWidget {
  const ManagementScreen({super.key});
  @override
  State<ManagementScreen> createState() => _ManagementScreenState();
}

class _ManagementScreenState extends State<ManagementScreen> {
  List<Map<String, dynamic>> facilities = [];
  int? fid;
  int facilityTotal = 0;
  String tab = 'bookings', bookingStatus = 'pending';
  Map<String, String> bookingRange = {};
  bool loading = true, formOpen = false;
  String? error;
  DateTime? focusShiftDate;
  late Future<dynamic> request;
  String get base => '/manage/facilities/$fid';
  String get initialStatus => tab == 'bookings'
      ? bookingStatus
      : tab == 'payments'
      ? 'submitted'
      : tab == 'announcements'
      ? 'active'
      : '';
  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    try {
      final data = await AuthController.instance.request(
        'GET',
        '/manage/facilities?paged=1&per_page=20',
      );
      if (!mounted) return;
      final items = data is Map ? data['items'] as List : data as List;
      final previous = facilities
          .where((r) => asInt(r['id']) == fid)
          .firstOrNull;
      facilities = items
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      facilityTotal = data is Map ? asInt(data['total']) : facilities.length;
      if (fid != null &&
          previous != null &&
          !facilities.any((r) => asInt(r['id']) == fid)) {
        facilities.add(previous);
      }
      if (facilities.isNotEmpty) {
        fid ??= asInt(facilities.first['id']);
        request = fetch();
      }
      setState(() => loading = false);
    } on AccountException catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e.message;
        });
      }
    }
  }

  Future<dynamic> fetch() => AuthController.instance.request(
    'GET',
    tab == 'profile'
        ? base
        : tab == 'stats'
        ? '$base/statistics'
        : '$base/$tab?${Uri(queryParameters: {'paged': '1', 'per_page': '20', 'status': initialStatus, if (tab == 'bookings') ...bookingRange, if (tab == 'shifts') 'date': managementDate(focusShiftDate ?? DateTime.now())}).query}',
  );
  void reload() {
    if (mounted && fid != null) setState(() => request = fetch());
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<bool> act(
    String method,
    String path, [
    Map<String, dynamic>? data,
  ]) async {
    try {
      await AuthController.instance.request(method, path, data);
      announcementsRevision.value++;
      reload();
      return true;
    } on AccountException catch (e) {
      if (formOpen) rethrow;
      notice(e.message);
      return false;
    }
  }

  Future<void> edit(
    String title,
    Map<String, String> labels,
    Map<String, dynamic> initial,
    Future<bool> Function(Map<String, dynamic>) save, {
    Map<String, Map<String, String>> choices = const {},
    Map<String, List<String>> sections = const {},
    String? summary,
  }) async {
    formOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => EntityEditor(
          title: title,
          labels: labels,
          initial: initial,
          save: save,
          choices: choices,
          sections: sections,
          summary: summary,
        ),
      );
    } finally {
      formOpen = false;
    }
  }

  Future<void> review(Map<String, dynamic> row, String action) => edit(
    action == 'confirm'
        ? 'تثبيت الموعد'
        : action == 'verify'
        ? 'التحقق من التحويل'
        : 'الاعتذار / رفض الطلب',
    {
      'note': action == 'reject' && row['status'] == 'confirmed'
          ? 'سبب الاعتذار (مطلوب)'
          : 'ملاحظة للمستخدم (اختياري)',
    },
    {},
    (values) => act('POST', '$base/$tab/${row['id']}/$action', values),
    summary:
        '${row['user_name'] ?? ''}\n${row['doctor_name'] ?? ''}\n${row['requested_date'] ?? ''} • ${row['arrival_time'] ?? ''}\n${tab == 'bookings' ? 'رقم الطابور: ${row['queue_number'] ?? 'غير محدد'}' : 'مرجع التحويل: ${row['provider_reference']}'}',
  );
  Future<void> remove(String path) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إيقاف هذا السجل؟'),
        content: const Text('سيُخفى من العرض مع حفظ تاريخ المواعيد السابقة.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('إيقاف'),
          ),
        ],
      ),
    );
    if (yes == true) {
      final ok = await act('DELETE', path);
      if (ok && path == base) {
        fid = null;
        await initialize();
      }
    }
  }

  Future<Map<String, dynamic>?> pickDoctor() => pickManagementRecord(
    context,
    title: 'البحث في أطباء المؤسسة',
    labelKey: 'full_name',
    detailKey: 'specialty',
    loadPage: (p) async => Map<String, dynamic>.from(
      await AuthController.instance.request(
        'GET',
        '$base/doctors?${Uri(queryParameters: p).query}',
      ) as Map,
    ),
  );
  Future<void> lookupDoctor() async {
    final row = await pickDoctor();
    if (mounted && row != null) await editDoctor(row);
  }

  Future<void> editAnnouncement([Map<String, dynamic>? row]) async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    await edit(
      row == null ? 'إعلان جديد' : 'تعديل الإعلان',
      {
        'title': 'عنوان الإعلان',
        'body': 'نص الإعلان',
        'kind': 'نوع الإعلان',
        'starts_on': 'يبدأ في',
        'ends_on': 'ينتهي في',
      },
      row ?? {'kind': 'news', 'starts_on': today, 'ends_on': today},
      (v) => act(
        row == null ? 'POST' : 'PATCH',
        '$base/announcements${row == null ? '' : '/${row['id']}'}',
        v,
      ),
      choices: {
        'kind': {
          'news': 'خبر المرفق',
          'visiting_doctor': 'طبيب زائر',
          'doctor_absent': 'اعتذار طبيب',
          'schedule_change': 'تغيير الدوام',
        },
      },
    );
  }

  Future<void> editDoctor([Map<String, dynamic>? row]) async {
    try {
      final all =
          await AuthController.instance.request('GET', '/specialties') as List;
      final profile = await AuthController.instance.request('GET', base) as Map;
      final ids = (profile['specialty_ids'] as List? ?? []).map(asInt).toSet();
      if (!mounted) return;
      await edit(
        row == null ? 'إضافة طبيب' : 'تعديل بيانات الطبيب',
        {
          'full_name': 'اسم الطبيب كاملًا',
          'specialty_id': 'العيادة / التخصص',
          'qualifications': 'المؤهلات الفعلية (اختياري)',
          'experience_years': 'سنوات الخبرة (اختياري)',
          'biography': 'نبذة الطبيب (اختياري)',
        },
        row ?? {},
        (v) {
          final years = managementSearch(v['experience_years'] as String);
          v['experience_years'] = years.isEmpty ? null : int.parse(years);
          v['specialty_id'] = int.parse(v['specialty_id'] as String);
          return act(
            row == null ? 'POST' : 'PATCH',
            '$base/doctors${row == null ? '' : '/${row['assignment_id']}'}',
            v,
          );
        },
        choices: {
          'specialty_id': {
            for (final s in all)
              if (ids.contains(asInt(s['id']))) '${s['id']}': '${s['name']}',
          },
        },
        sections: const {
          'البيانات الأساسية': ['full_name', 'specialty_id'],
          'المؤهلات والخبرة': ['qualifications', 'experience_years'],
          'نبذة الطبيب': ['biography'],
        },
        summary: row == null
            ? null
            : '${row['full_name']} • ${row['specialty']}',
      );
    } on AccountException catch (e) {
      notice(e.message);
    }
  }

  Future<void> editShift([
    Map<String, dynamic>? row,
    DateTime? selectedDate,
  ]) async {
    try {
      final doctors = row == null
          ? (await AuthController.instance.request(
              'GET',
              '$base/doctors',
            ) as List).map((d) => Map<String, dynamic>.from(d as Map)).toList()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      if (row == null && doctors.isEmpty) {
        notice('أضف الطبيب إلى المرفق أولًا من قسم الأطباء.');
        return;
      }
      final date =
          DateTime.tryParse('${row?['schedule_date']}') ??
          selectedDate ??
          DateUtils.dateOnly(DateTime.now());
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => ShiftEditor(
          date: date,
          doctors: doctors,
          existing: row,
          save: (payload) async {
            await AuthController.instance.request(
              row == null ? 'POST' : 'PATCH',
              '$base/shifts${row == null ? '' : '/${row['id']}'}',
              payload,
            );
            if (!mounted) return true;
            focusShiftDate = DateTime.tryParse('${payload['schedule_date']}');
            reload();
            return true;
          },
        ),
      );
    } on AccountException catch (e) {
      notice(e.message);
    }
  }

  Future<void> profileEdit(
    Map<String, dynamic> row, [
    String section = 'general',
  ]) async {
    await edit(
      section == 'bank'
          ? 'الحساب المصرفي للمرفق'
          : section == 'location'
          ? 'العنوان والموقع'
          : 'بيانات المرفق والتواصل',
      {
        if (section == 'general') ...{
          'name': 'اسم المرفق',
          'phone': 'رقم التواصل',
          'email': 'البريد الإلكتروني (اختياري)',
          'hours': 'ساعات العمل',
          'description': 'نبذة المرفق',
        },
        if (section == 'location') ...{
          'address': 'العنوان',
          'maps_url': 'رابط Google Maps (اختياري)',
          'latitude': 'خط العرض (اختياري)',
          'longitude': 'خط الطول (اختياري)',
        },
        if (section == 'bank') ...{
          'bank_name': 'اسم المصرف',
          'bank_account_name': 'صاحب الحساب',
          'bank_account_number': 'رقم الحساب',
          'bank_iban': 'IBAN (اختياري)',
        },
      },
      row,
      (v) async {
        v.removeWhere(
          (key, value) => '$value'.trim() == '${row[key] ?? ''}'.trim(),
        );
        if (v.isEmpty) return true;
        for (final key in ['latitude', 'longitude']) {
          if (!v.containsKey(key)) continue;
          if ((v[key] as String).isEmpty) {
            v.remove(key);
          } else {
            v[key] = double.parse(v[key] as String);
          }
        }
        final ok = await act('PATCH', base, v);
        if (ok && mounted) {
          setState(() {
            final index = facilities.indexWhere((f) => asInt(f['id']) == fid);
            if (index >= 0) facilities[index] = {...facilities[index], ...v};
          });
        }
        return ok;
      },
    );
  }

  Future<void> createManager() async {
    await edit(
      'فتح حساب مسؤول لهذا المرفق',
      {
        'full_name': 'الاسم الكامل',
        'phone': 'رقم الهاتف',
        'password': 'كلمة مرور مؤقتة (8 أحرف على الأقل)',
      },
      {},
      (v) => act('POST', '/manage/accounts', {...v, 'facility_id': fid}),
    );
  }

  Future<void> createFacility() async {
    try {
      final specs =
          await AuthController.instance.request('GET', '/specialties') as List;
      if (!mounted) return;
      await edit(
        'إضافة مرفق طبي',
        {
          'name': 'اسم المرفق',
          'type': 'نوع المرفق',
          'address': 'العنوان',
          'phone': 'رقم التواصل',
          'hours': 'ساعات العمل',
          'description': 'نبذة المرفق',
          'specialty_id': 'التخصص الأول',
        },
        {'type': 'مستشفى'},
        (v) async {
          v['specialty_id'] = int.parse(v['specialty_id'] as String);
          final saved = await act('POST', '/manage/facilities', v);
          if (saved) await initialize();
          return saved;
        },
        choices: {
          'type': {
            for (final t in ['مستشفى', 'مصحة', 'مركز صحي', 'مختبر طبي']) t: t,
          },
          'specialty_id': {for (final s in specs) '${s['id']}': '${s['name']}'},
        },
      );
    } on AccountException catch (e) {
      notice(e.message);
    }
  }

  Future<void> addSpecialty() async {
    try {
      final specs =
          await AuthController.instance.request('GET', '/specialties') as List;
      if (!mounted) return;
      await edit(
        'إضافة تخصص للمرفق',
        {'add_specialty_id': 'التخصص'},
        {},
        (v) => act('PATCH', base, {
          'add_specialty_id': int.parse(v['add_specialty_id'] as String),
        }),
        choices: {
          'add_specialty_id': {
            for (final s in specs) '${s['id']}': '${s['name']}',
          },
        },
      );
    } on AccountException catch (e) {
      notice(e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('إدارة المؤسسة'),
      actions: [
        if (AuthController.instance.user?.roleId == 1)
          PopupMenuButton<String>(
            tooltip: 'إدارة النظام',
            onSelected: (v) => v == 'facility'
                ? createFacility()
                : v == 'specialty'
                ? addSpecialty()
                : v == 'manager'
                ? createManager()
                : remove(base),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'facility', child: Text('إضافة مرفق')),
              PopupMenuItem(value: 'manager', child: Text('فتح حساب مسؤول')),
              PopupMenuItem(value: 'specialty', child: Text('إضافة تخصص')),
              PopupMenuItem(value: 'delete', child: Text('إيقاف المرفق')),
            ],
          ),
        IconButton(
          tooltip: 'تحديث',
          onPressed: fid == null ? null : reload,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : fid == null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Text(
                error ?? 'لم يُسند حسابك إلى مرفق بعد. تواصل مع مدير النظام.',
              ),
            ),
          )
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: const CircleAvatar(child: MedicalCrescentIcon()),
                    title: Text(
                      '${facilities.firstWhere((r) => asInt(r['id']) == fid)['name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '$facilityTotal مرافق متاحة • بحث وتبديل',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: const Icon(Icons.manage_search_rounded),
                    onTap: () async {
                      final f = await pickManagementRecord(
                        context,
                        title: 'اختر المؤسسة التي تديرها',
                        labelKey: 'name',
                        detailKey: 'address',
                        loadPage: (p) async => Map<String, dynamic>.from(
                          await AuthController.instance.request(
                            'GET',
                            '/manage/facilities?${Uri(queryParameters: p).query}',
                          ) as Map,
                        ),
                      );
                      if (mounted && f != null) {
                        setState(() {
                          fid = asInt(f['id']);
                          if (!facilities.any((r) => asInt(r['id']) == fid)) {
                            facilities.add(f);
                          }
                          request = fetch();
                        });
                      }
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: ManagementTabs(
                  values: const {
                    'stats': 'الإحصائيات',
                    'bookings': 'الحجوزات',
                    'doctors': 'الأطباء',
                    'shifts': 'العيادات والفترات',
                    'profile': 'المؤسسة',
                    'announcements': 'الإعلانات',
                    'payments': 'التحويلات',
                  },
                  selected: tab,
                  onChanged: (v) => setState(() {
                    tab = v;
                    if (v == 'bookings') {
                      bookingStatus = 'pending';
                      bookingRange = {};
                    }
                    request = fetch();
                  }),
                ),
              ),
              Expanded(
                child: FutureBuilder<dynamic>(
                  key: ValueKey('$fid/$tab'),
                  future: request,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              snapshot.error is AccountException
                                  ? (snapshot.error as AccountException).message
                                  : 'تعذر تحميل البيانات',
                            ),
                            TextButton(
                              onPressed: reload,
                              child: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (tab == 'profile') {
                      return FacilityProfilePanel(
                        profile: Map<String, dynamic>.from(
                          snapshot.data as Map,
                        ),
                        onEdit: (section) => profileEdit(
                          Map<String, dynamic>.from(snapshot.data as Map),
                          section,
                        ),
                        onToggleBank: (v) =>
                            act('PATCH', base, {'bank_transfer_enabled': v}),
                      );
                    }
                    if (tab == 'stats') {
                      return ManagementStatistics(
                        initial: Map<String, dynamic>.from(
                          snapshot.data as Map,
                        ),
                        load: (p) async => Map<String, dynamic>.from(
                          await AuthController.instance.request(
                            'GET',
                            '$base/statistics?${Uri(queryParameters: p).query}',
                          ) as Map,
                        ),
                        onBookings: (filters) => setState(() {
                          bookingStatus = filters['status'] ?? '';
                          bookingRange = {
                            for (final key in ['from', 'to'])
                              if (filters[key] != null) key: filters[key]!,
                          };
                          tab = 'bookings';
                          request = fetch();
                        }),
                      );
                    }
                    final data = snapshot.data;
                    final rows =
                        (data is Map ? data['items'] as List : data as List)
                            .map((r) => Map<String, dynamic>.from(r as Map))
                            .toList();
                    return ManagementWorkspace(
                      key: ValueKey('$fid/$tab'),
                      tab: tab,
                      rows: rows,
                      total: data is Map ? asInt(data['total']) : rows.length,
                      metadata: data is Map
                          ? data as Map<String, dynamic>
                          : const {},
                      initialStatus: initialStatus,
                      initialFilters: tab == 'bookings'
                          ? bookingRange
                          : const {},
                      selectedDate: focusShiftDate,
                      collectionSearch: (p) async => Map<String, dynamic>.from(
                        await AuthController.instance.request(
                          'GET',
                          '$base/$tab?${Uri(queryParameters: p).query}',
                        ) as Map,
                      ),
                      onLookupDoctor: lookupDoctor,
                      onPickDoctor: pickDoctor,
                      onCreateShift: (d) => editShift(null, d),
                      onCreate: tab == 'doctors'
                          ? () => editDoctor()
                          : tab == 'announcements'
                          ? () => editAnnouncement()
                          : null,
                      onEdit: (r) => tab == 'doctors'
                          ? editDoctor(r)
                          : tab == 'shifts'
                          ? editShift(r)
                          : editAnnouncement(r),
                      onRemove: (r) => remove(
                        '$base/$tab/${tab == 'doctors' ? r['assignment_id'] : r['id']}',
                      ),
                      onReview: review,
                    );
                  },
                ),
              ),
            ],
          ),
  );
}
