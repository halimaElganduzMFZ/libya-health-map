import 'package:flutter/material.dart';

import '../data/account.dart';
import 'management_calendar.dart';
import 'pagination.dart';

class EntityEditor extends StatefulWidget {
  const EntityEditor({
    super.key,
    required this.title,
    required this.labels,
    required this.initial,
    required this.save,
    this.choices = const {},
    this.sections = const {},
    this.summary,
  });
  final String title;
  final Map<String, String> labels;
  final Map<String, dynamic> initial;
  final Map<String, Map<String, String>> choices;
  final Map<String, List<String>> sections;
  final String? summary;
  final Future<bool> Function(Map<String, dynamic>) save;
  @override
  State<EntityEditor> createState() => _EntityEditorState();
}

class _EntityEditorState extends State<EntityEditor> {
  late final controls = {
    for (final key in widget.labels.keys)
      key: TextEditingController(text: widget.initial[key]?.toString() ?? ''),
  };
  final queryControl = TextEditingController();
  String query = '', section = '';
  String? error;
  bool saving = false;
  @override
  void dispose() {
    for (final c in controls.values) {
      c.dispose();
    }
    queryControl.dispose();
    super.dispose();
  }

  Future<void> save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final ok = await widget.save({
        for (final field in controls.entries)
          field.key: field.value.text.trim(),
      });
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context);
        return;
      }
      setState(() => error = 'تعذر حفظ البيانات. راجع الحقول وأعد المحاولة.');
    } on AccountException catch (e) {
      if (mounted) setState(() => error = e.message);
    } on FormatException catch (_) {
      if (mounted) setState(() => error = 'راجع الأرقام والحقول المطلوبة.');
    } catch (_) {
      if (mounted) setState(() => error = 'تعذر الاتصال. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget field(MapEntry<String, String> entry) {
    final control = controls[entry.key]!;
    final choices = widget.choices[entry.key];
    if (choices != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InkWell(
          onTap: saving
              ? null
              : () async {
                  final row = await pickManagementRecord(
                    context,
                    title: entry.value,
                    rows: [
                      for (final c in choices.entries)
                        {'value': c.key, 'name': c.value},
                    ],
                    labelKey: 'name',
                  );
                  if (mounted && row != null) {
                    setState(() => control.text = '${row['value']}');
                  }
                },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: entry.value,
              filled: true,
              fillColor: Colors.white,
              suffixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(choices[control.text] ?? 'اضغط للبحث والاختيار'),
          ),
        ),
      );
    }
    final isDate = [
      'starts_on',
      'ends_on',
      'schedule_date',
    ].contains(entry.key);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        key: ValueKey('edit-${entry.key}'),
        controller: control,
        enabled: !saving,
        obscureText: entry.key == 'password',
        readOnly: isDate,
        maxLines:
            [
              'body',
              'description',
              'biography',
              'qualifications',
            ].contains(entry.key)
            ? 3
            : 1,
        keyboardType: entry.key == 'phone'
            ? TextInputType.phone
            : ['experience_years', 'latitude', 'longitude'].contains(entry.key)
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : null,
        decoration: InputDecoration(
          labelText: entry.value,
          filled: true,
          fillColor: Colors.white,
          suffixIcon: isDate ? const Icon(Icons.calendar_month_outlined) : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onTap: isDate
            ? () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate:
                      DateTime.tryParse(control.text) ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (mounted && date != null) {
                  setState(() => control.text = managementDate(date));
                }
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.labels.entries
        .where(
          (e) => query.isNotEmpty
              ? managementMatches({'label': e.value}, query)
              : section.isEmpty ||
                    (widget.sections[section]?.contains(e.key) ?? false),
        )
        .toList();
    return PopScope(
      canPop: !saving,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .9,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              if (widget.labels.length > 3)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: TextField(
                    controller: queryControl,
                    onChanged: (v) => setState(() => query = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'ابحث داخل حقول التعديل',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                    ),
                  ),
                ),
              if (widget.sections.isNotEmpty)
                ManagementTabs(
                  values: {
                    '': 'كل البيانات',
                    for (final s in widget.sections.keys) s: s,
                  },
                  selected: section,
                  onChanged: (v) => setState(() {
                    section = v;
                    query = '';
                    queryControl.clear();
                  }),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (widget.summary != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 18),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDF3FF),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(widget.summary!),
                      ),
                    if (visible.isEmpty)
                      const Center(child: Text('لا يوجد حقل يطابق البحث')),
                    for (final f in visible) field(f),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      FilledButton.icon(
                        onPressed: saving ? null : save,
                        icon: saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(saving ? 'جارٍ الحفظ…' : 'حفظ البيانات'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
