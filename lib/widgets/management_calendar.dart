import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'brand_mark.dart';
import 'pagination.dart';

/// Called after a filter rebuild so even a long clinic selector brings the
/// first matching doctor's name into view without selecting that doctor.
void revealManagementResult(
  GlobalKey key,
  FocusNode focusNode, {
  GlobalKey? afterFilterKey,
}) {
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    // A long selector can leave results outside ListView's build cache.
    // Reveal its bottom first so the first result can be laid out and focused.
    if (key.currentContext == null) {
      final anchorContext = afterFilterKey?.currentContext;
      if (anchorContext == null || !anchorContext.mounted) return;
      final box = anchorContext.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final scrollable = Scrollable.maybeOf(anchorContext, axis: Axis.vertical);
      if (scrollable == null) return;
      final viewport = RenderAbstractViewport.of(box);
      final offset =
          viewport.getOffsetToReveal(box, 0).offset + box.size.height;
      final position = scrollable.position;
      final duration = MediaQuery.disableAnimationsOf(anchorContext)
          ? const Duration(milliseconds: 1)
          : const Duration(milliseconds: 320);
      await position.animateTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
        duration: duration,
        curve: Curves.easeOutCubic,
      );
      if (key.currentContext == null) {
        await WidgetsBinding.instance.endOfFrame;
      }
    }
    final context = key.currentContext;
    if (context == null || !context.mounted) return;
    focusNode.requestFocus();
    Scrollable.ensureVisible(
      context,
      alignment: .06,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  });
}

String managementDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const managementMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
String managementDayLabel(DateTime d) =>
    '${const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'][d.weekday - 1]} ${d.day} ${managementMonths[d.month - 1]}';

String managementSearch(String text) {
  var result = text
      .toLowerCase()
      .replaceAll(RegExp('[ًٌٍَُِّْـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i');
  }
  return result;
}

bool managementMatches(Map<String, dynamic> row, String query) {
  final text = managementSearch(row.values.whereType<Object>().join(' '));
  return managementSearch(query)
      .trim()
      .split(RegExp(r'\s+'))
      .every(text.contains);
}

/// A local-date calendar. Badges reflect records supplied by the server; a dot
/// is not an indication that the public booking queue has been opened.
class ManagementCalendar extends StatefulWidget {
  const ManagementCalendar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.counts = const {},
  });
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;
  final Map<String, int> counts;
  @override
  State<ManagementCalendar> createState() => _ManagementCalendarState();
}

class _ManagementCalendarState extends State<ManagementCalendar> {
  late DateTime month = DateTime(widget.selected.year, widget.selected.month);
  @override
  void didUpdateWidget(covariant ManagementCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      month = DateTime(widget.selected.year, widget.selected.month);
    }
  }

  @override
  Widget build(BuildContext context) {
    final offset = (month.weekday + 1) % 7; // Saturday first in RTL.
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((days + offset) / 7).ceil() * 7;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE3EAF5)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'الشهر السابق',
                onPressed: () => setState(
                  () => month = DateTime(month.year, month.month - 1),
                ),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              Expanded(
                child: Text(
                  '${managementMonths[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'الشهر التالي',
                onPressed: () => setState(
                  () => month = DateTime(month.year, month.month + 1),
                ),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              TextButton(
                onPressed: () =>
                    widget.onSelected(DateUtils.dateOnly(DateTime.now())),
                child: const Text('اليوم'),
              ),
            ],
          ),
          Row(
            children: [
              for (final day in ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'])
                Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: const TextStyle(color: Color(0xFF8290A7)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 44,
              crossAxisSpacing: 3,
              mainAxisSpacing: 3,
            ),
            itemBuilder: (context, index) {
              final day = index - offset + 1;
              if (day < 1 || day > days) return const SizedBox();
              final date = DateTime(month.year, month.month, day);
              final selected = DateUtils.isSameDay(date, widget.selected);
              final today = DateUtils.isSameDay(date, DateTime.now());
              final count = widget.counts[managementDate(date)] ?? 0;
              return Semantics(
                label: '${managementDate(date)}، $count سجلات',
                selected: selected,
                button: true,
                child: InkWell(
                  key: ValueKey('calendar-${managementDate(date)}'),
                  borderRadius: BorderRadius.circular(13),
                  onTap: () => widget.onSelected(date),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.colorScheme.primary
                          : today
                          ? const Color(0xFFEDF3FF)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$day',
                          style: TextStyle(
                            fontWeight: selected || today
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? Colors.white
                                : const Color(0xFF26334A),
                          ),
                        ),
                        if (count > 0)
                          Text(
                            '$count',
                            style: TextStyle(
                              fontSize: 9,
                              color: selected
                                  ? Colors.white
                                  : theme.colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        else
                          const SizedBox(height: 13),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

Future<Map<String, dynamic>?> pickManagementRecord(
  BuildContext context, {
  required String title,
  List<Map<String, dynamic>> rows = const [],
  required String labelKey,
  String? detailKey,
  Future<Map<String, dynamic>> Function(Map<String, String>)? loadPage,
}) => showModalBottomSheet<Map<String, dynamic>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _RecordPicker(
    title: title,
    rows: rows,
    labelKey: labelKey,
    detailKey: detailKey,
    loadPage: loadPage,
  ),
);

class _RecordPicker extends StatefulWidget {
  const _RecordPicker({
    required this.title,
    required this.rows,
    required this.labelKey,
    this.detailKey,
    this.loadPage,
  });
  final String title, labelKey;
  final String? detailKey;
  final List<Map<String, dynamic>> rows;
  final Future<Map<String, dynamic>> Function(Map<String, String>)? loadPage;
  @override
  State<_RecordPicker> createState() => _RecordPickerState();
}

class _RecordPickerState extends State<_RecordPicker> {
  String query = '';
  int page = 1, total = 0, generation = 0;
  bool busy = false;
  String? error;
  Timer? debounce;
  List<Map<String, dynamic>> remote = [];
  @override
  void initState() {
    super.initState();
    if (widget.loadPage != null) load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    generation++;
    super.dispose();
  }

  Future<void> load({int target = 1}) async {
    if (widget.loadPage == null) return;
    final run = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await widget.loadPage!({
        'paged': '1',
        'q': query,
        'page': '$target',
        'per_page': '10',
      });
      if (mounted && run == generation) {
        setState(() {
          remote = (data['items'] as List)
              .map((r) => Map<String, dynamic>.from(r as Map))
              .toList();
          total = int.parse('${data['total']}');
          page = target;
          busy = false;
        });
      }
    } catch (_) {
      if (mounted && run == generation) {
        setState(() {
          busy = false;
          error = 'تعذر تحميل القائمة';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.rows
        .where((r) => managementMatches(r, query))
        .toList();
    final rows = widget.loadPage == null
        ? filtered.skip((page - 1) * 10).take(10).toList()
        : remote;
    final count = widget.loadPage == null ? filtered.length : total;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .76,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) {
                generation++;
                debounce?.cancel();
                setState(() {
                  query = v;
                  page = 1;
                });
                if (widget.loadPage != null) {
                  debounce = Timer(const Duration(milliseconds: 300), load);
                }
              },
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'ابحث بالاسم أو التخصص أو العنوان',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (busy) const LinearProgressIndicator(minHeight: 2),
            if (error != null)
              TextButton(
                onPressed: () => load(target: page),
                child: Text('$error • أعد المحاولة'),
              ),
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      child: Text(
                        busy ? 'جارٍ البحث…' : 'لا توجد نتائج مطابقة',
                      ),
                    )
                  : ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) => ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 5),
                        leading: const CircleAvatar(
                          child: MedicalCrescentIcon(),
                        ),
                        title: Text('${rows[i][widget.labelKey]}'),
                        subtitle: widget.detailKey == null
                            ? null
                            : Text('${rows[i][widget.detailKey] ?? ''}'),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: busy
                            ? null
                            : () => Navigator.pop(context, rows[i]),
                      ),
                    ),
            ),
            PageNavigator(
              page: page,
              total: count,
              pageSize: 10,
              busy: busy,
              onPage: (p) {
                if (widget.loadPage != null) {
                  load(target: p);
                } else {
                  setState(() => page = p);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
