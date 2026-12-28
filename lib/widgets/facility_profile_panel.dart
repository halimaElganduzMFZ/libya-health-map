import 'package:flutter/material.dart';

import 'management_calendar.dart';
import 'pagination.dart';

class FacilityProfilePanel extends StatefulWidget {
  const FacilityProfilePanel({
    super.key,
    required this.profile,
    required this.onEdit,
    required this.onToggleBank,
  });
  final Map<String, dynamic> profile;
  final ValueChanged<String> onEdit;
  final ValueChanged<bool> onToggleBank;
  @override
  State<FacilityProfilePanel> createState() => _FacilityProfilePanelState();
}

class _FacilityProfilePanelState extends State<FacilityProfilePanel> {
  String section = '', query = '';
  @override
  Widget build(BuildContext context) {
    final groups = <String, Map<String, String>>{
      'general': {
        'name': 'اسم المؤسسة',
        'phone': 'رقم التواصل',
        'email': 'البريد الإلكتروني',
        'hours': 'ساعات العمل',
        'description': 'نبذة المؤسسة',
      },
      'location': {
        'address': 'العنوان',
        'maps_url': 'رابط الخريطة',
        'latitude': 'خط العرض',
        'longitude': 'خط الطول',
      },
      'bank': {
        'bank_name': 'اسم المصرف',
        'bank_account_name': 'صاحب الحساب',
        'bank_account_number': 'رقم الحساب',
        'bank_iban': 'IBAN',
      },
    };
    final labels = {
      'general': 'البيانات والتواصل',
      'location': 'العنوان والموقع',
      'bank': 'الحساب المصرفي',
    };
    final visible = groups.entries
        .where(
          (g) => query.isNotEmpty
              ? managementMatches({
                  'name': labels[g.key],
                  'fields': g.value.values.join(' '),
                  for (final k in g.value.keys) k: widget.profile[k],
                }, query)
              : section.isEmpty || section == g.key,
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
      children: [
        Text(
          '${widget.profile['name']}',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'ابحث عن بيانات المؤسسة أو الحقل المطلوب',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(18)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ManagementTabs(
          values: {'': 'كل البيانات', ...labels},
          selected: section,
          onChanged: (v) => setState(() => section = v),
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('لا توجد بيانات تطابق البحث.'),
          ),
        for (final group in visible)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE3EAF5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        labels[group.key]!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => widget.onEdit(group.key),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('تعديل'),
                    ),
                  ],
                ),
                for (final field in group.value.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          field.value,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF8290A7),
                          ),
                        ),
                        SelectableText(
                          '${widget.profile[field.key] ?? ''}'.trim().isEmpty
                              ? 'لم يضف بعد'
                              : '${widget.profile[field.key]}',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                if (group.key == 'bank')
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إتاحة التحويل المصرفي'),
                    subtitle: const Text(
                      'فعّل بعد مراجعة الحساب واسم المستفيد.',
                    ),
                    value: '${widget.profile['bank_transfer_enabled']}' == '1',
                    onChanged: widget.onToggleBank,
                  ),
                if (group.key == 'location')
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Text(
                      'راجع إحداثيات المدخل ميدانيًا. رابط الخريطة وحده لا يحدد إحداثيات الوجهة داخل التطبيق.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8290A7)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
