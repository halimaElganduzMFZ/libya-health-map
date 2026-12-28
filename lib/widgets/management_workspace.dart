import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import 'management_calendar.dart';
import 'brand_mark.dart';
import 'pagination.dart';

typedef ManagementRows = List<Map<String, dynamic>>;
const managementStatuses = {
  'pending': 'قيد المراجعة',
  'confirmed': 'مثبت',
  'cancelled': 'ملغي',
  'rejected': 'مرفوض',
};
const managementPeriods = {
  'morning': 'صباحي',
  'midday': 'ظهيرة',
  'evening': 'مسائي',
  'night': 'ليلي',
};
String managementClock(dynamic minutes) {
  final n = int.tryParse('$minutes');
  if (n == null) return 'غير محدد';
  return '${(n ~/ 60).toString().padLeft(2, '0')}:${(n % 60).toString().padLeft(2, '0')}';
}

String managementMoney(dynamic value) =>
    '${((num.tryParse('$value') ?? 0) / 1000).toStringAsFixed(3)} د.ل';

class ManagementWorkspace extends StatefulWidget {
  const ManagementWorkspace({
    super.key,
    required this.tab,
    required this.rows,
    required this.onEdit,
    required this.onRemove,
    required this.onReview,
    required this.onCreateShift,
    this.onCreate,
    this.bookingSearch,
    this.collectionSearch,
    this.metadata = const {},
    this.initialStatus = '',
    this.initialFilters = const {},
    this.onLookupDoctor,
    this.onPickDoctor,
    this.total,
    this.selectedDate,
  });
  final String tab, initialStatus;
  final ManagementRows rows;
  final Map<String, dynamic> metadata;
  final Map<String, String> initialFilters;
  final int? total;
  final DateTime? selectedDate;
  final ValueChanged<Map<String, dynamic>> onEdit, onRemove;
  final void Function(Map<String, dynamic>, String) onReview;
  final ValueChanged<DateTime> onCreateShift;
  final VoidCallback? onCreate, onLookupDoctor;
  final Future<Map<String, dynamic>?> Function()? onPickDoctor;
  final Future<Map<String, dynamic>> Function(
    Map<String, String>,
  )? bookingSearch,
      collectionSearch;
  @override
  State<ManagementWorkspace> createState() => _ManagementWorkspaceState();
}

class _ManagementWorkspaceState extends State<ManagementWorkspace> {
  String query = '', status = '', specialty = '', doctor = '', scope = 'all';
  DateTime selected = DateUtils.dateOnly(DateTime.now());
  bool busy = false, revealAfterLoad = false;
  String? error;
  Timer? debounce;
  final searchControl = TextEditingController();
  final resultScroll = ScrollController();
  final firstResultKey = GlobalKey(), clinicFiltersKey = GlobalKey();
  final firstResultFocus = FocusNode(debugLabel: 'أول نتيجة');
  int generation = 0, page = 1, pageSize = 20, total = 0;
  late ManagementRows bookings;
  late Map<String, dynamic> metadata;
  late Map<String, String> range;
  bool get isBooking => widget.tab == 'bookings';
  bool get shifts => widget.tab == 'shifts';
  Future<Map<String, dynamic>> Function(Map<String, String>)? get loader =>
      widget.collectionSearch ?? (isBooking ? widget.bookingSearch : null);
  @override
  void initState() {
    super.initState();
    selected = widget.selectedDate ?? selected;
    bookings = widget.rows;
    metadata = widget.metadata;
    range = Map.of(widget.initialFilters);
    status = widget.initialStatus;
    total = widget.total ?? bookings.length;
    pageSize = int.tryParse('${metadata['per_page']}') ?? 20;
  }

  @override
  void didUpdateWidget(covariant ManagementWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDate != null &&
        widget.selectedDate != oldWidget.selectedDate) {
      selected = widget.selectedDate!;
    }
    if (!identical(oldWidget.metadata, widget.metadata) ||
        (loader == null && oldWidget.rows != widget.rows)) {
      if (loader != null &&
          (query.isNotEmpty ||
              specialty.isNotEmpty ||
              doctor.isNotEmpty ||
              scope != 'all' ||
              status != widget.initialStatus ||
              page != 1 ||
              pageSize != 20 ||
              range.isNotEmpty)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) searchPage(target: page);
        });
      } else {
        bookings = widget.rows;
        metadata = widget.metadata;
        total = widget.total ?? bookings.length;
        page = 1;
      }
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    searchControl.dispose();
    resultScroll.dispose();
    firstResultFocus.dispose();
    generation++;
    super.dispose();
  }

  void changed(
    VoidCallback update, {
    bool typing = false,
    bool reveal = false,
  }) {
    generation++;
    debounce?.cancel();
    setState(() {
      update();
      page = 1;
      revealAfterLoad = reveal;
    });
    if (loader == null) {
      if (reveal) {
        revealResults();
      }
      return;
    }
    if (typing) {
      debounce = Timer(const Duration(milliseconds: 300), searchPage);
    } else {
      searchPage();
    }
  }

  Map<String, String> parameters(int next) => {
    'paged': '1',
    'page': '$next',
    'per_page': '$pageSize',
    'q': query,
    'status': shifts && ['open', 'closed'].contains(scope) ? scope : status,
    if (specialty.isNotEmpty) 'specialty': specialty,
    if (doctor.isNotEmpty) 'doctor': doctor,
    if (isBooking) ...range,
    if (isBooking && scope == 'day') 'date': managementDate(selected),
    if (isBooking && scope == 'upcoming')
      'from': managementDate(DateTime.now()),
    if (shifts && scope == 'all') 'date': managementDate(selected),
    if (shifts && scope == 'reference') 'scope': 'reference',
  };
  Future<void> searchPage({int? target}) async {
    if (!mounted || loader == null) return;
    final run = ++generation, next = target ?? 1;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await loader!(parameters(next));
      if (!mounted || run != generation) return;
      final items = (result['items'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      final count = int.parse('${result['total']}');
      final pages = (count / pageSize).ceil().clamp(1, 1000000);
      if (next > pages) {
        await searchPage(target: pages);
        return;
      }
      setState(() {
        bookings = items;
        total = count;
        metadata = result;
        page = next;
        busy = false;
      });
      if (revealAfterLoad) {
        revealAfterLoad = false;
        revealResults();
      }
    } catch (_) {
      if (mounted && run == generation) {
        setState(() {
          busy = false;
          error = 'تعذر تحميل النتائج. أعد المحاولة.';
        });
      }
    }
  }

  void changePage(int next) {
    FocusScope.of(context).unfocus();
    revealAfterLoad = true;
    if (loader != null) {
      searchPage(target: next);
    } else {
      setState(() => page = next);
      revealResults();
    }
  }

  void revealResults() {
    if (firstResultKey.currentContext == null &&
        clinicFiltersKey.currentContext == null &&
        resultScroll.hasClients) {
      resultScroll.jumpTo(0);
    }
    revealManagementResult(
      firstResultKey,
      firstResultFocus,
      afterFilterKey: clinicFiltersKey,
    );
  }

  Map<String, String> get statusTabs => switch (widget.tab) {
    'bookings' => {
      'pending': 'غير المؤكدة',
      'confirmed': 'المثبتة',
      '': 'كل الحجوزات',
      'cancelled': 'الملغاة',
      'rejected': 'المعتذر عنها',
    },
    'doctors' => {'': 'كل الأطباء', 'incomplete': 'ملفات تحتاج استكمالًا'},
    'payments' => {
      'submitted': 'للمراجعة',
      'paid': 'تم التحقق',
      'rejected': 'مرفوضة',
      '': 'كل التحويلات',
    },
    'announcements' => {
      'active': 'منشورة الآن',
      'scheduled': 'قادمة',
      'expired': 'منتهية',
      'stopped': 'متوقفة',
      '': 'كل الإعلانات',
    },
    _ => {},
  };
  ManagementRows localRows() {
    final source = loader == null ? widget.rows : bookings;
    if (loader != null) return source;
    final result = source.where((row) {
      if (!managementMatches(row, query)) return false;
      if (specialty.isNotEmpty && row['specialty'] != specialty) return false;
      if (doctor.isNotEmpty &&
          (row['doctor_name'] ?? row['full_name']) != doctor) {
        return false;
      }
      if (isBooking && status.isNotEmpty && row['status'] != status) {
        return false;
      }
      if (isBooking &&
          scope == 'day' &&
          row['requested_date'] != managementDate(selected)) {
        return false;
      }
      if (widget.tab == 'doctors' &&
          status == 'incomplete' &&
          '${row['qualifications'] ?? ''}'.isNotEmpty &&
          '${row['biography'] ?? ''}'.isNotEmpty &&
          row['experience_years'] != null) {
        return false;
      }
      if (shifts) {
        if (scope == 'reference') return row['schedule_date'] == null;
        if (scope == 'open' &&
            (int.tryParse('${row['max_cases']}') ?? 0) == 0) {
          return false;
        }
        if (scope == 'closed' &&
            (int.tryParse('${row['max_cases']}') ?? 0) > 0) {
          return false;
        }
        if (scope == 'all') {
          return row['schedule_date'] == managementDate(selected) ||
              (row['schedule_date'] == null &&
                  int.tryParse('${row['weekday']}') == selected.weekday);
        }
      }
      return true;
    }).toList();
    if (isBooking) {
      result.sort((a, b) {
        final date = '${b['requested_date']}'.compareTo(
          '${a['requested_date']}',
        );
        return date != 0
            ? date
            : '${a['arrival_time']}'.compareTo('${b['arrival_time']}');
      });
    }
    if (shifts) {
      result.sort(
        (a, b) => (int.tryParse('${a['start_minutes']}') ?? 1440).compareTo(
          int.tryParse('${b['start_minutes']}') ?? 1440,
        ),
      );
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = localRows();
    final count = loader == null ? filtered.length : total;
    final rows = loader == null
        ? filtered.skip((page - 1) * pageSize).take(pageSize).toList()
        : filtered;
    final specialties =
        (metadata['specialties'] as List? ??
                widget.rows
                    .map((r) => r['specialty'])
                    .where((s) => s != null && '$s'.isNotEmpty)
                    .toSet()
                    .toList())
            .map((s) => '$s')
            .toList()
          ..sort();
    final counts = <String, int>{};
    for (final row in widget.rows) {
      final key = row[isBooking ? 'requested_date' : 'schedule_date'];
      if (key != null) counts['$key'] = (counts['$key'] ?? 0) + 1;
    }
    final days = <String, ManagementRows>{};
    if (isBooking) {
      for (final row in rows) {
        (days['${row['requested_date']}'] ??= []).add(row);
      }
    }
    final dayKeys = days.keys.toList()..sort((a, b) => b.compareTo(a));
    final content = ListView(
      scrollCacheExtent: ScrollCacheExtent.pixels(2000),
      controller: resultScroll,
      key: PageStorageKey('management-${widget.tab}'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        _intro(context, count),
        const SizedBox(height: 14),
        if (statusTabs.isNotEmpty)
          ManagementTabs(
            values: statusTabs,
            selected: status,
            onChanged: (v) => changed(() => status = v),
          ),
        const SizedBox(height: 12),
        TextField(
          key: ValueKey('search-${widget.tab}'),
          controller: searchControl,
          maxLength: 100,
          onChanged: (v) => changed(() => query = v, typing: true),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: Colors.white,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'مسح البحث',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      searchControl.clear();
                      changed(() => query = '');
                    },
                  ),
            hintText: isBooking
                ? 'اسم المريض، الهاتف، الطبيب أو رقم الطابور'
                : widget.tab == 'doctors'
                ? 'ابحث عن الطبيب أو العيادة أو المؤهلات'
                : 'ابحث في كل التفاصيل',
            hintStyle: const TextStyle(fontSize: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: Color(0xFFE3EAF5)),
            ),
          ),
        ),
        if (isBooking) ...[
          const SizedBox(height: 10),
          _chips(
            {'all': 'كل الأيام', 'day': 'يوم محدد', 'upcoming': 'القادمة'},
            scope,
            (v) => changed(() {
              scope = v;
              range.clear();
            }),
          ),
          if (range.isNotEmpty)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('الفترة: ${range['from']} — ${range['to']}'),
              trailing: TextButton(
                onPressed: () => changed(() => range.clear()),
                child: const Text('كل التواريخ'),
              ),
            ),
        ],
        if (shifts) ...[
          const SizedBox(height: 10),
          ManagementTabs(
            values: const {
              'all': 'التقويم',
              'all_dates': 'كل الفترات',
              'open': 'بسعة حجز',
              'closed': 'مغلقة',
              'reference': 'المراجع الأسبوعية',
            },
            selected: scope,
            onChanged: (v) => changed(() => scope = v),
          ),
        ],
        if ((shifts && scope == 'all') || (isBooking && scope == 'day')) ...[
          const SizedBox(height: 10),
          ManagementCalendar(
            selected: selected,
            counts: loader == null ? counts : const {},
            onSelected: (d) => changed(() => selected = d),
          ),
          const SizedBox(height: 10),
          Text(
            managementDayLabel(selected),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
        if (specialties.length > 1 && !isBooking) ...[
          const SizedBox(height: 10),
          Padding(
            key: clinicFiltersKey,
            padding: EdgeInsets.zero,
            child: _chips(
              {'': 'كل العيادات', for (final s in specialties) s: s},
              specialty,
              (v) {
                FocusScope.of(context).unfocus();
                changed(() {
                  specialty = v;
                  doctor = '';
                }, reveal: true);
              },
            ),
          ),
        ],
        if (shifts)
          OutlinedButton.icon(
            onPressed: () async {
              Map<String, dynamic>? row;
              if (widget.onPickDoctor != null) {
                row = await widget.onPickDoctor!();
              } else {
                row = await pickManagementRecord(
                  context,
                  title: 'تصفية حسب الطبيب',
                  rows: [
                    {'name': 'كل الأطباء', 'value': ''},
                    for (final d
                        in widget.rows
                            .map((r) => '${r['doctor_name']}')
                            .toSet())
                      {'name': d, 'value': d},
                  ],
                  labelKey: 'name',
                );
              }
              if (mounted && row != null) {
                changed(
                  () => doctor = '${row!['full_name'] ?? row['value'] ?? ''}',
                );
              }
            },
            icon: const Icon(Icons.person_search_outlined),
            label: Text(doctor.isEmpty ? 'تصفية حسب الطبيب' : doctor),
          ),
        if (doctor.isNotEmpty)
          TextButton(
            onPressed: () => changed(() => doctor = ''),
            child: const Text('عرض كل الأطباء'),
          ),
        if (widget.tab == 'doctors' && widget.onLookupDoctor != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton.icon(
              onPressed: widget.onLookupDoctor,
              icon: const Icon(Icons.manage_search_rounded),
              label: const Text('ابحث عن طبيب لفتح صفحة تعديله'),
            ),
          ),
        if (widget.onCreate != null && !shifts)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FilledButton.icon(
              onPressed: widget.onCreate,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                widget.tab == 'doctors' ? 'إضافة طبيب' : 'إعلان جديد',
              ),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                '$count نتيجة • صفحة $page',
                style: const TextStyle(color: Color(0xFF77859B), fontSize: 12),
              ),
            ),
            if (busy)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (error != null)
          ListTile(
            title: Text(error!),
            trailing: IconButton(
              tooltip: 'إعادة المحاولة',
              onPressed: searchPage,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        if (!busy && rows.isEmpty)
          Focus(
            key: firstResultKey,
            focusNode: firstResultFocus,
            child: Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 40,
                    color: Color(0xFF8290A7),
                  ),
                  SizedBox(height: 10),
                  Text('لا توجد نتائج مطابقة'),
                  Text('غيّر التبويب أو البحث أو اليوم المحدد.'),
                ],
              ),
            ),
          )
        else if (isBooking) ...[
          for (final day in dayKeys) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12, top: 6),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FD),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 19,
                    color: Color(0xFF5279CF),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateTime.tryParse(day) == null
                              ? day
                              : managementDayLabel(DateTime.parse(day)),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          day,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF77859B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${days[day]!.length} في الصفحة',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
            for (final row in days[day]!)
              row == rows.first
                  ? Focus(
                      key: firstResultKey,
                      focusNode: firstResultFocus,
                      child: IgnorePointer(
                        ignoring: busy,
                        child: _card(context, row),
                      ),
                    )
                  : IgnorePointer(ignoring: busy, child: _card(context, row)),
          ],
        ] else ...[
          for (var i = 0; i < rows.length; i++)
            i == 0
                ? Focus(
                    key: firstResultKey,
                    focusNode: firstResultFocus,
                    child: IgnorePointer(
                      ignoring: busy,
                      child: _card(context, rows[i]),
                    ),
                  )
                : IgnorePointer(ignoring: busy, child: _card(context, rows[i])),
        ],
        PageNavigator(
          page: page,
          total: count,
          pageSize: pageSize,
          busy: busy,
          onPage: changePage,
          onPageSize: (size) => changed(() => pageSize = size),
        ),
      ],
    );
    if (!shifts) return content;
    return Column(
      children: [
        Expanded(child: content),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => widget.onCreateShift(selected),
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة فترة / فتح طابور الحجز'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _intro(BuildContext context, int visible) {
    final titles = {
      'bookings': 'طلبات المرضى',
      'shifts': 'خطّط يوم العيادة',
      'doctors': 'فريقك الطبي',
      'announcements': 'أخبار المرفق',
      'payments': 'مراجعة التحويلات',
    };
    final subtitles = {
      'bookings': 'ابحث عن الطلب وراجع تفاصيله قبل تثبيته.',
      'shifts': 'اختر اليوم والعيادة والطبيب، ثم حدّد عدد الحالات.',
      'doctors': 'ملفات واضحة، وتعديل سريع لبيانات كل طبيب.',
      'announcements': 'انشر أخبار الأطباء وتغييرات مواعيد العمل.',
      'payments': 'تحقق من وصول المبلغ قبل اعتماد السداد.',
    };
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF254678), Color(0xFF487CB6)],
        ),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titles[widget.tab] ?? '',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitles[widget.tab] ?? '',
            style: const TextStyle(color: Color(0xFFD9E7FA), fontSize: 12),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _badge(
                '$visible ${widget.tab == 'doctors' ? 'ملف طبيب' : 'سجل'}',
                light: true,
              ),
              if (widget.tab == 'bookings')
                _badge(
                  '${bookings.where((r) => r['status'] == 'pending').length} للمراجعة في النتائج المحملة',
                  light: true,
                )
              else
                _badge('$visible في العرض الحالي', light: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chips(
    Map<String, String> values,
    String value,
    ValueChanged<String> onChange,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final entry in values.entries)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 7),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: value == entry.key,
              onSelected: (_) => onChange(entry.key),
            ),
          ),
      ],
    ),
  );
  Widget _badge(
    String text, {
    bool light = false,
    Color color = const Color(0xFF5279CF),
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: light
          ? Colors.white.withValues(alpha: .14)
          : color.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        color: light ? Colors.white : color,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
  Widget _line(IconData? icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        icon == null
            ? const MedicalCrescentIcon(size: 17, color: Color(0xFF7F8CA3))
            : Icon(icon, size: 17, color: const Color(0xFF7F8CA3)),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );
  Widget _card(BuildContext context, Map<String, dynamic> row) {
    final tab = widget.tab;
    final booking = tab == 'bookings';
    final shift = tab == 'shifts';
    final name =
        '${booking ? row['user_name'] : row['title'] ?? row['full_name'] ?? row['doctor_name'] ?? row['user_name'] ?? ''}';
    final capacity = int.tryParse('${row['max_cases']}') ?? 0;
    final occupied = int.tryParse('${row['active_bookings']}');
    final full = occupied != null && capacity > 0 && occupied >= capacity;
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFE3EAF5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: const Color(0xFFEDF3FC),
                foregroundColor: const Color(0xFF5279CF),
                child: tab == 'doctors'
                    ? const MedicalCrescentIcon()
                    : Icon(
                        booking
                            ? Icons.person_outline_rounded
                            : shift
                            ? Icons.schedule_rounded
                            : Icons.campaign_outlined,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (row['specialty'] != null)
                      Text(
                        '${row['specialty']}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8290A7),
                        ),
                      ),
                  ],
                ),
              ),
              if (booking)
                _badge(
                  managementStatuses[row['status']] ?? '${row['status']}',
                  color: row['status'] == 'confirmed'
                      ? const Color(0xFF198774)
                      : const Color(0xFFB47A19),
                ),
            ],
          ),
          if (booking) ...[
            _line(null, '${row['doctor_name']}'),
            _line(Icons.phone_outlined, '${row['contact_phone']}'),
            _line(
              Icons.event_outlined,
              '${row['requested_date']} • ${row['arrival_time']}',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                _badge('رقم الطابور: ${row['queue_number'] ?? 'غير محدد'}'),
                _badge('طلب #${row['id']}'),
                if (row['payment_status'] != null)
                  _badge(switch (row['payment_status']) {
                    'paid' => 'تم السداد',
                    'submitted' => 'تحويل للمراجعة',
                    _ => 'لم يسدد',
                  }),
              ],
            ),
            if ('${row['review_note'] ?? ''}'.isNotEmpty)
              _line(Icons.notes_rounded, '${row['review_note']}'),
            if (['pending', 'confirmed'].contains(row['status'])) ...[
              const Divider(height: 25),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (row['status'] == 'pending')
                    FilledButton.icon(
                      onPressed: () => widget.onReview(row, 'confirm'),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('تثبيت الموعد'),
                    ),
                  TextButton.icon(
                    onPressed: () => widget.onReview(row, 'reject'),
                    icon: const Icon(Icons.event_busy_outlined),
                    label: Text(
                      row['status'] == 'confirmed'
                          ? 'اعتذار عن الموعد المثبت'
                          : 'اعتذار',
                    ),
                  ),
                ],
              ),
            ],
          ],
          if (shift) ...[
            _line(
              Icons.access_time_rounded,
              '${managementPeriods[row['period']] ?? row['period']} • ${managementClock(row['start_minutes'])} — ${managementClock(row['end_minutes'])}',
            ),
            if (row['clinic_name'] != null || row['clinic_number'] != null)
              _line(
                Icons.meeting_room_outlined,
                '${row['clinic_name'] ?? 'العيادة'} ${row['clinic_number'] ?? ''}',
              ),
            if (row['schedule_date'] == null)
              _line(
                Icons.info_outline_rounded,
                'مرجع أسبوعي غير مؤرخ؛ راجع توفر الطبيب قبل فتح الحجز.',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                _badge(
                  capacity == 0
                      ? 'الحجز مغلق'
                      : full
                      ? 'العدد مكتمل'
                      : 'الحجز مفتوح',
                  color: capacity == 0 || full
                      ? const Color(0xFFB47A19)
                      : const Color(0xFF198774),
                ),
                _badge(
                  occupied == null
                      ? 'السعة: $capacity'
                      : '$occupied / $capacity حالة',
                ),
                _badge(managementMoney(row['fee_minor'])),
              ],
            ),
            if (occupied != null && capacity > 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (occupied / capacity).clamp(0, 1),
                    minHeight: 6,
                    backgroundColor: const Color(0xFFEDF2FA),
                  ),
                ),
              ),
          ],
          if (tab == 'doctors') ...[
            if ('${row['qualifications'] ?? ''}'.isNotEmpty)
              _line(Icons.school_outlined, '${row['qualifications']}'),
            if ('${row['biography'] ?? ''}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${row['biography']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          if (tab == 'announcements') ...[
            const SizedBox(height: 10),
            Text('${row['body']}'),
            _line(
              Icons.date_range_outlined,
              '${row['starts_on']} — ${row['ends_on']}',
            ),
            if ('${row['is_active']}' == '0') _badge('متوقف'),
          ],
          if (tab == 'payments') ...[
            _line(
              Icons.receipt_long_outlined,
              'مرجع التحويل: ${row['provider_reference']}',
            ),
            _line(
              Icons.payments_outlined,
              '${managementMoney(row['amount_minor'])} • ${switch (row['status']) {
                'submitted' => 'بانتظار التحقق',
                'paid' => 'تم التحقق',
                'rejected' => 'مرفوض',
                _ => row['status'],
              }}',
            ),
            if (row['status'] == 'submitted')
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => widget.onReview(row, 'verify'),
                    child: const Text('تحققت من وصول المبلغ'),
                  ),
                  TextButton(
                    onPressed: () => widget.onReview(row, 'reject'),
                    child: const Text('رفض المرجع'),
                  ),
                ],
              ),
          ],
          if (['doctors', 'shifts', 'announcements'].contains(tab)) ...[
            const Divider(height: 25),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => widget.onEdit(row),
                  icon: const Icon(Icons.tune_rounded),
                  label: Text(
                    shift ? 'تعديل الفترة والطابور' : 'تعديل البيانات',
                  ),
                ),
                TextButton.icon(
                  onPressed: () => widget.onRemove(row),
                  icon: const Icon(Icons.pause_circle_outline_rounded),
                  label: const Text('إيقاف'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
