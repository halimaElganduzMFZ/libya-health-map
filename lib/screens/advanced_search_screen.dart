import 'package:flutter/material.dart';

import '../data/directory.dart';
import '../data/facility_search.dart';
import '../data/account.dart';
import '../widgets/app_navigation.dart';
import '../widgets/pagination.dart';
import 'auth_screen.dart';
import '../widgets/brand_mark.dart';
import 'schedule_screen.dart';

class AdvancedSearchScreen extends StatefulWidget {
  const AdvancedSearchScreen({
    super.key,
    this.initialSpecialty = 'الكل',
    this.initialQuery = '',
    this.embedded = false,
  });
  final String initialSpecialty;
  final String initialQuery;
  final bool embedded;
  @override
  State<AdvancedSearchScreen> createState() => _AdvancedSearchScreenState();
}

class _SearchData {
  const _SearchData(this.facilities, this.doctors, this.doctorError);
  final List<Facility> facilities;
  final List<DoctorSearchEntry> doctors;
  final bool doctorError;
}

class _AdvancedSearchScreenState extends State<AdvancedSearchScreen> {
  final query = TextEditingController();
  late FacilitySearchFilter filter;
  late Future<_SearchData> request;
  bool alphabetical = false;
  @override
  void initState() {
    super.initState();
    query.text = widget.initialQuery;
    AuthController.instance.addListener(accountChanged);
    filter = FacilitySearchFilter(specialty: widget.initialSpecialty);
    request = load();
  }

  Future<_SearchData> load() async {
    final doctors = DoctorSearchRepository()
        .load()
        .then<List<DoctorSearchEntry>?>((v) => v, onError: (_) => null);
    final facilities = await DirectoryRepository().load();
    final index = await doctors;
    return _SearchData(facilities, index ?? [], index == null);
  }

  @override
  void dispose() {
    AuthController.instance.removeListener(accountChanged);
    query.dispose();
    super.dispose();
  }

  void accountChanged() {
    if (mounted) setState(() {});
  }

  FacilitySearchFilter current({
    String? specialty,
    String? address,
    String? doctor,
    String? type,
    bool clearFacility = false,
    bool? saved,
    bool? schedule,
  }) => FacilitySearchFilter(
    query: query.text,
    specialty: specialty ?? filter.specialty,
    address: address ?? filter.address,
    doctor: doctor ?? filter.doctor,
    type: type ?? filter.type,
    facilityId: clearFacility ? null : filter.facilityId,
    savedOnly: saved ?? filter.savedOnly,
    withSchedule: schedule ?? filter.withSchedule,
  );
  void reset() => setState(() {
    query.clear();
    filter = const FacilitySearchFilter();
  });
  Future<void> editFilters(List<Facility> facilities) async {
    final selected = await showModalBottomSheet<FacilitySearchFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF7F9FD),
      builder: (_) => _FilterSheet(filter: current(), facilities: facilities),
    );
    if (selected != null && mounted) setState(() => filter = selected);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: widget.embedded
        ? null
        : AppBottomBar(
            index: 1,
            onSelected: (index) => openAppTab(context, index),
          ),
    appBar: AppBar(
      title: const Text('البحث المتقدم'),
      leading: IconButton(
        tooltip: 'رجوع',
        onPressed: () => Navigator.maybePop(context),
        icon: const Icon(
          Icons.arrow_forward_rounded,
          textDirection: TextDirection.ltr,
        ),
      ),
    ),
    body: FutureBuilder<_SearchData>(
      future: request,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, color: brandBlue, size: 36),
                const Text('تعذّر تحميل بيانات البحث'),
                TextButton(
                  onPressed: () => setState(() => request = load()),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        final active = current();
        final results = data.facilities
            .where(
              (f) => active.matches(
                f,
                data.doctors,
                DirectoryRepository.favoriteIds,
              ),
            )
            .toList();
        if (alphabetical) {
          results.sort(
            (a, b) =>
                normalizeArabic(a.name).compareTo(normalizeArabic(b.name)),
          );
        }
        final tags = <(String, VoidCallback)>[
          if (filter.specialty != 'الكل')
            (
              filter.specialty,
              () => setState(() => filter = current(specialty: 'الكل')),
            ),
          if (filter.type != 'الكل')
            (filter.type, () => setState(() => filter = current(type: 'الكل'))),
          if (filter.facilityId != null)
            (
              data.facilities.firstWhere((f) => f.id == filter.facilityId).name,
              () => setState(() => filter = current(clearFacility: true)),
            ),
          if (filter.address.isNotEmpty)
            (
              'العنوان: ${filter.address}',
              () => setState(() => filter = current(address: '')),
            ),
          if (filter.doctor.isNotEmpty)
            (
              'الطبيب: ${filter.doctor}',
              () => setState(() => filter = current(doctor: '')),
            ),
          if (filter.savedOnly)
            ('المفضلة', () => setState(() => filter = current(saved: false))),
          if (filter.withSchedule)
            (
              'لديه جدول منشور',
              () => setState(() => filter = current(schedule: false)),
            ),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            const Text(
              'رعاية أقرب، وبحث أسهل',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: brandInk,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'ابحث باسم المرفق أو الطبيب أو اكتب الشارع الذي تريده.',
              style: TextStyle(color: Color(0xFF8793A7), fontSize: 13),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: query,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'مثال: شارع بنغازي، عيون، الحكمة…',
                prefixIcon: const Icon(Icons.search_rounded, color: brandBlue),
                suffixIcon: query.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(query.clear),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(19),
                  borderSide: const BorderSide(color: Color(0xFFE1E8F4)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(19),
                  borderSide: const BorderSide(color: Color(0xFFE1E8F4)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => editFilters(data.facilities),
                    icon: const Icon(Icons.tune_rounded, size: 19),
                    label: Text(
                      tags.isEmpty
                          ? 'تخصيص البحث'
                          : 'تخصيص البحث (${tags.length})',
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(onPressed: reset, child: const Text('مسح الكل')),
              ],
            ),
            const SizedBox(height: 10),
            if (tags.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  for (final tag in tags)
                    InputChip(
                      label: Text(tag.$1, style: const TextStyle(fontSize: 11)),
                      onDeleted: tag.$2,
                      backgroundColor: const Color(0xFFEEF2FC),
                      side: BorderSide.none,
                    ),
                ],
              ),
            if (data.doctorError)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3DC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'تعذّر تحميل أسماء الأطباء. البحث بالمرافق والعناوين متاح؛ نتائج البحث بأسماء الأطباء غير مكتملة.',
                      style: TextStyle(fontSize: 12),
                    ),
                    TextButton(
                      onPressed: () => setState(() => request = load()),
                      child: const Text('إعادة تحميل الأسماء'),
                    ),
                  ],
                ),
              ),
            if (query.text.isEmpty && tags.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 7,
                  children: [
                    for (final suggestion in [
                      'شارع بنغازي',
                      'الدائري الثالث',
                      'العيون',
                      'الأسنان',
                    ])
                      ActionChip(
                        label: Text(
                          suggestion,
                          style: const TextStyle(fontSize: 12),
                        ),
                        avatar: const Icon(Icons.north_west_rounded, size: 14),
                        onPressed: () =>
                            setState(() => query.text = suggestion),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${results.length} مرفق يطابق بحثك',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: brandInk,
                      fontSize: 16,
                    ),
                  ),
                ),
                PopupMenuButton<bool>(
                  tooltip: 'ترتيب النتائج',
                  initialValue: alphabetical,
                  onSelected: (v) => setState(() => alphabetical = v),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: false,
                      checked: !alphabetical,
                      child: const Text('ترتيب الدليل'),
                    ),
                    CheckedPopupMenuItem(
                      value: true,
                      checked: alphabetical,
                      child: const Text('الاسم من أ إلى ي'),
                    ),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.sort_rounded, color: brandBlue),
                  ),
                ),
              ],
            ),
            if (results.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.search_off_rounded,
                      size: 42,
                      color: brandBlue,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'لم نجد نتائج بهذه الاختيارات',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'احذف أحد الفلاتر أو جرّب اسم الشارع دون تفاصيل إضافية.',
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: reset,
                      child: const Text('إعادة ضبط البحث'),
                    ),
                  ],
                ),
              ),
            PagedItems<Facility>(
              items: results,
              identity: results.map((f) => f.id).join(','),
              builder: (context, facility, index) => _SearchResult(
                facility: facility,
                specialty: filter.specialty,
                doctors: data.doctors
                    .where(
                      (d) =>
                          d.facilityId == facility.id &&
                          (filter.specialty == 'الكل' ||
                              filter.specialty == 'مصحات بكافة التخصصات' ||
                              d.specialty == filter.specialty) &&
                          (filter.doctor.isNotEmpty
                              ? matchesWords(d.name, filter.doctor)
                              : query.text.trim().isNotEmpty &&
                                    matchesWords(d.name, query.text)),
                    )
                    .toList(),
                onFavorite: () => toggleSavedFacility(context, facility.id),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'نتائج العنوان تعتمد على البيانات المسجلة. أسماء الأطباء مأخوذة من الجداول المنشورة ولا تعني تواجدهم اليوم.',
              style: TextStyle(color: Color(0xFF8793A7), fontSize: 11),
            ),
          ],
        );
      },
    ),
  );
}

class _SearchResult extends StatelessWidget {
  const _SearchResult({
    required this.facility,
    required this.specialty,
    required this.doctors,
    required this.onFavorite,
  });
  final Facility facility;
  final String specialty;
  final List<DoctorSearchEntry> doctors;
  final VoidCallback onFavorite;
  void open(BuildContext context, [DoctorSearchEntry? doctor]) =>
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => VisitScreen(
            facility: facility,
            specialty: doctor?.specialty ?? specialty,
            initialDoctor: doctor?.name,
            initialDate: doctor?.lastDate,
          ),
        ),
      );
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        borderRadius: BorderRadius.circular(23),
        onTap: () => open(context),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF3FD),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      facility.isMultispecialty
                          ? Icons.apartment_rounded
                          : Icons.location_on_outlined,
                      color: brandBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          facility.type,
                          style: const TextStyle(
                            fontSize: 11,
                            color: brandBlue,
                          ),
                        ),
                        Text(
                          facility.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: brandInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onFavorite,
                    tooltip: 'حفظ المرفق',
                    icon: Icon(
                      DirectoryRepository.favoriteIds.contains(facility.id)
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: brandBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 17,
                    color: Color(0xFF8793A7),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      facility.address,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8793A7),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  for (final s in facility.specialties.take(3))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F6F7),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        s,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF588F84),
                        ),
                      ),
                    ),
                  if (facility.specialties.length > 3)
                    Text(
                      '+${facility.specialties.length - 3}',
                      style: const TextStyle(color: brandBlue),
                    ),
                ],
              ),
              if (doctors.isNotEmpty) ...[
                const Divider(height: 26, color: Color(0xFFEDF0F6)),
                const Text(
                  'أطباء مطابقون في الجداول المنشورة',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8793A7)),
                ),
                for (final doctor in doctors)
                  TextButton.icon(
                    onPressed: () => open(context, doctor),
                    icon: const Icon(Icons.person_outline_rounded, size: 17),
                    label: Text(
                      doctor.name,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      facility.hasDoctorSchedule
                          ? 'استكشف العيادات والمواعيد'
                          : 'استكشف خدمات المركز',
                      style: const TextStyle(
                        fontSize: 12,
                        color: brandBlue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_back_rounded,
                    textDirection: TextDirection.ltr,
                    color: brandBlue,
                    size: 19,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter, required this.facilities});
  final FacilitySearchFilter filter;
  final List<Facility> facilities;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String specialty, type;
  late int? facilityId;
  late bool saved, schedule;
  late TextEditingController address, doctor;
  @override
  void initState() {
    super.initState();
    final f = widget.filter;
    specialty = f.specialty;
    type = f.type;
    facilityId = f.facilityId;
    saved = f.savedOnly;
    schedule = f.withSchedule;
    address = TextEditingController(text: f.address);
    doctor = TextEditingController(text: f.doctor);
  }

  @override
  void dispose() {
    address.dispose();
    doctor.dispose();
    super.dispose();
  }

  Widget dropdown(
    String label,
    String value,
    List<String> values,
    ValueChanged<String?> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: DropdownButtonFormField<String>(
      key: ValueKey('filter-$label'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
      ),
      items: values
          .map(
            (s) => DropdownMenuItem(
              value: s,
              child: Text(
                label == 'مرفق محدد'
                    ? (s == 'all'
                          ? 'كل المرافق'
                          : widget.facilities
                                .firstWhere((f) => '${f.id}' == s)
                                .name)
                    : s,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: change,
    ),
  );
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .86,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'خصّص بحثك',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: brandInk,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق دون تطبيق',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.viewInsetsOf(context).bottom + 12,
              ),
              children: [
                const Text(
                  'اجمع الفلاتر للوصول إلى النتيجة الأنسب لك.',
                  style: TextStyle(color: Color(0xFF8793A7), fontSize: 12),
                ),
                const SizedBox(height: 20),
                dropdown(
                  'التخصص',
                  specialty,
                  {
                    'الكل',
                    'مصحات بكافة التخصصات',
                    ...widget.facilities.expand((f) => f.specialties),
                  }.toList(),
                  (v) => setState(() => specialty = v!),
                ),
                dropdown(
                  'نوع المرفق',
                  type,
                  {'الكل', ...widget.facilities.map((f) => f.type)}.toList(),
                  (v) => setState(() => type = v!),
                ),
                dropdown('مرفق محدد', facilityId?.toString() ?? 'all', [
                  'all',
                  ...widget.facilities.map((f) => '${f.id}'),
                ], (v) => setState(() => facilityId = int.tryParse(v!))),
                TextField(
                  controller: address,
                  decoration: InputDecoration(
                    labelText: 'المنطقة أو الشارع',
                    hintText: 'مثلًا: شارع بنغازي',
                    prefixIcon: const Icon(Icons.place_outlined),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: doctor,
                  decoration: InputDecoration(
                    labelText: 'اسم الطبيب',
                    hintText: 'الاسم أو جزء منه',
                    prefixIcon: const Icon(Icons.person_search_outlined),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'المرافق المفضلة فقط',
                    style: TextStyle(fontSize: 14),
                  ),
                  value: saved,
                  onChanged: (v) => setState(() => saved = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'مرافق لديها جدول أطباء منشور',
                    style: TextStyle(fontSize: 14),
                  ),
                  subtitle: const Text(
                    'وجود جدول لا يعني التوفر اليوم',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: schedule,
                  onChanged: (v) => setState(() => schedule = v),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  FacilitySearchFilter(
                    query: widget.filter.query,
                    specialty: specialty,
                    type: type,
                    facilityId: facilityId,
                    address: address.text.trim(),
                    doctor: doctor.text.trim(),
                    savedOnly: saved,
                    withSchedule: schedule,
                  ),
                ),
                icon: const Icon(Icons.search_rounded),
                label: const Text('عرض النتائج'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
