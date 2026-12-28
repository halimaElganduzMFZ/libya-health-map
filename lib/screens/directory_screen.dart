import 'package:flutter/material.dart';

import '../data/directory.dart';
import '../data/facility_search.dart';
import '../data/account.dart';
import '../widgets/app_navigation.dart';
import '../widgets/pagination.dart';
import 'auth_screen.dart';
import 'advanced_search_screen.dart';
import 'schedule_screen.dart';

const primary = Color(0xFF5279CF);
const navy = Color(0xFF26334A);
const muted = Color(0xFF8793A7);

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({
    super.key,
    this.initialSpecialty = 'الكل',
    this.initialSavedOnly = false,
    this.embedded = false,
  });
  final String initialSpecialty;
  final bool initialSavedOnly, embedded;
  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  final repository = DirectoryRepository();
  final search = TextEditingController();
  late Future<List<Facility>> request;
  final favorites = DirectoryRepository.favoriteIds;
  String specialty = 'الكل', facilityType = 'الكل';
  bool savedOnly = false;
  @override
  void initState() {
    super.initState();
    specialty = widget.initialSpecialty;
    savedOnly = widget.initialSavedOnly;
    AuthController.instance.addListener(accountChanged);
    request = repository.load();
  }

  @override
  void dispose() {
    AuthController.instance.removeListener(accountChanged);
    search.dispose();
    super.dispose();
  }

  void accountChanged() {
    if (mounted) setState(() {});
  }

  void resetFilters() => setState(() {
    specialty = widget.initialSpecialty;
    facilityType = 'الكل';
    search.clear();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.initialSpecialty == 'الكل'
        ? null
        : AppBar(title: Text(widget.initialSpecialty)),
    bottomNavigationBar: widget.embedded
        ? null
        : AppBottomBar(
            index: savedOnly ? 2 : 0,
            onSelected: (index) => openAppTab(context, index),
          ),
    body: SafeArea(
      bottom: false,
      child: FutureBuilder<List<Facility>>(
        future: request,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 40, color: muted),
                  const SizedBox(height: 12),
                  const Text('تعذّر تحميل الدليل'),
                  TextButton(
                    onPressed: () =>
                        setState(() => request = repository.load()),
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final facilities = snapshot.data!
              .where(
                (f) =>
                    (!savedOnly || favorites.contains(f.id)) &&
                    (facilityType == 'الكل' || facilityType == f.type) &&
                    matchesSpecialty(f, specialty) &&
                    matchesWords(
                      '${f.name} ${f.address} ${f.specialties.join(' ')}',
                      search.text,
                    ),
              )
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
            children: [
              _Header(saved: savedOnly),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: const Color(0xFFEDF0F6)),
                      ),
                      child: TextField(
                        controller: search,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'مرفق صحي، تخصص…',
                          hintStyle: const TextStyle(
                            color: muted,
                            fontSize: 13,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: muted,
                            size: 22,
                          ),
                          suffixIcon: search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'مسح البحث',
                                  onPressed: () {
                                    search.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 16,
                          ),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  PopupMenuButton<String>(
                    tooltip: 'نوع المرفق',
                    onSelected: (value) => setState(() => facilityType = value),
                    itemBuilder: (_) =>
                        ['الكل', 'مستشفى', 'مصحة', 'مركز صحي', 'عيادة', 'مختبر']
                            .map(
                              (type) => CheckedPopupMenuItem(
                                value: type,
                                checked: facilityType == type,
                                child: Text(type),
                              ),
                            )
                            .toList(),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: facilityType == 'الكل' ? primary : navy,
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
              if (!savedOnly && widget.initialSpecialty == 'الكل') ...[
                const SizedBox(height: 18),
                const _Hero(),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(child: _SectionTitle('التخصصات الطبية')),
                    if (specialty != 'الكل')
                      TextButton(
                        onPressed: () => setState(() => specialty = 'الكل'),
                        child: const Text('إلغاء التحديد'),
                      ),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    for (final item in const [
                      (
                        'القلب',
                        Icons.favorite_border_rounded,
                        Color(0xFFEEF0FF),
                        Color(0xFF7776C8),
                      ),
                      (
                        'الأسنان',
                        Icons.sentiment_satisfied_alt_rounded,
                        Color(0xFFEAF5F3),
                        Color(0xFF5AA99C),
                      ),
                      (
                        'الأطفال',
                        Icons.child_care_rounded,
                        Color(0xFFFFF4E5),
                        Color(0xFFD8A45D),
                      ),
                      (
                        'الباطنة',
                        Icons.monitor_heart_outlined,
                        Color(0xFFEAF0FC),
                        primary,
                      ),
                    ])
                      Expanded(
                        child: _SpecialtyTile(
                          label: item.$1,
                          icon: item.$2,
                          background: item.$3,
                          color: item.$4,
                          selected: specialty == item.$1,
                          onTap: () => setState(
                            () => specialty = specialty == item.$1
                                ? 'الكل'
                                : item.$1,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AdvancedSearchScreen(
                      initialSpecialty: specialty,
                      initialQuery: search.text,
                    ),
                  ),
                ),
                icon: const Icon(Icons.manage_search_rounded),
                label: const Text('البحث المتقدم • اسم، تخصص أو عنوان'),
              ),
              Row(
                children: [
                  Expanded(
                    child: _SectionTitle(
                      savedOnly ? 'مرافقك المفضلة' : 'المرافق الصحية',
                    ),
                  ),
                  if (DirectoryRepository.demo)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(end: 12),
                      child: Text(
                        'نسخة أولية',
                        style: TextStyle(color: muted, fontSize: 10),
                      ),
                    ),
                  TextButton(
                    onPressed: resetFilters,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(60, 28),
                    ),
                    child: const Text(
                      'عرض الكل',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (!DirectoryRepository.demo)
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 10),
                  child: Text(
                    DirectoryRepository.demo
                        ? 'اكتشف الدليل • بيانات تجريبية للتصميم'
                        : '${facilities.length} مرافق تطابق بحثك',
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ),
              const SizedBox(height: 9),
              if (facilityType != 'الكل')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: InputChip(
                      label: Text(facilityType),
                      onDeleted: () => setState(() => facilityType = 'الكل'),
                    ),
                  ),
                ),
              if (facilities.isEmpty)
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
                        color: muted,
                        size: 34,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        savedOnly
                            ? 'لم تضف أي مرفق للمفضلة بعد'
                            : 'لا توجد مرافق مطابقة',
                      ),
                      TextButton(
                        onPressed: resetFilters,
                        child: const Text('إعادة ضبط البحث'),
                      ),
                    ],
                  ),
                ),
              PagedItems<Facility>(
                items: facilities,
                identity: facilities.map((f) => f.id).join(','),
                builder: (context, f, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 13),
                  child: _FacilityCard(
                    facility: f,
                    saved: favorites.contains(f.id),
                    onFavorite: () => toggleSavedFacility(context, f.id),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            VisitScreen(facility: f, specialty: specialty),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.saved});
  final bool saved;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 44,
        height: 44,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEBEFF7)),
        ),
        child: const Crescent(),
      ),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              saved ? 'أماكنك المختارة' : 'أهلًا بك، دليلك بين يديك',
              style: const TextStyle(fontSize: 11, color: muted),
            ),
            const Text(
              'Libya Health',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: navy,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_on_outlined, color: primary, size: 17),
            SizedBox(width: 4),
            Text(
              'مصراتة',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFF6388DA), Color(0xFF4267BB)],
      ),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Stack(
      children: [
        const Positioned(left: -37, top: -38, child: _Orbit(size: 185)),
        const Positioned(left: -12, bottom: -70, child: _Orbit(size: 160)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x26FFFFFF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'دليل مصراتة الصحي',
                        style: TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'وجهتك للرعاية،\nبكل سهولة.',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 22,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'المكان المناسب يبدأ من هنا',
                      style: TextStyle(color: Color(0xFFDEE7FF), fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Expanded(
                flex: 4,
                child: SizedBox(
                  height: 102,
                  child: CustomPaint(painter: FacilityArt(hero: true)),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Orbit extends StatelessWidget {
  const _Orbit({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0x19FFFFFF), width: 1),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 17,
      color: navy,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _SpecialtyTile extends StatelessWidget {
  const _SpecialtyTile({
    required this.label,
    required this.icon,
    required this.background,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color background, color;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 49,
              height: 49,
              decoration: BoxDecoration(
                color: selected ? color : background,
                borderRadius: BorderRadius.circular(20),
              ),
              child: label == 'الأسنان'
                  ? Center(
                      child: SizedBox.square(
                        dimension: 25,
                        child: CustomPaint(
                          painter: ToothPainter(
                            selected ? Colors.white : color,
                          ),
                        ),
                      ),
                    )
                  : Icon(
                      icon,
                      color: selected ? Colors.white : color,
                      size: 25,
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: selected ? color : navy,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ToothPainter extends CustomPainter {
  const ToothPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 26, size.height / 26);
    final outline = Path()
      ..moveTo(12.8, 4)
      ..cubicTo(6, -1, 0, 3, 3, 11)
      ..cubicTo(5, 16, 4.5, 24, 8, 24)
      ..cubicTo(11, 24, 9, 15, 13, 15)
      ..cubicTo(17, 15, 15, 24, 18, 24)
      ..cubicTo(21.5, 24, 21, 16, 23, 11)
      ..cubicTo(26, 3, 20, -1, 12.8, 4)
      ..close();
    canvas.drawPath(
      outline,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ToothPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.facility,
    required this.saved,
    required this.onFavorite,
    required this.onTap,
  });
  final Facility facility;
  final bool saved;
  final VoidCallback onFavorite, onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(23),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(23),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 77,
              height: 103,
              decoration: BoxDecoration(
                color: const Color(0xFFEDF2FD),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Padding(
                padding: EdgeInsets.all(7),
                child: CustomPaint(painter: FacilityArt()),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F4FD),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          facility.type,
                          style: const TextStyle(fontSize: 10, color: primary),
                        ),
                      ),
                      const Spacer(),
                      InkResponse(
                        onTap: onFavorite,
                        radius: 20,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            saved
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 20,
                            color: saved ? const Color(0xFFD7808F) : muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    facility.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    facility.specialties.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: muted),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 12,
                        color: muted,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          facility.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10, color: muted),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_back_rounded,
                        size: 16,
                        color: primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class FacilityScreen extends StatelessWidget {
  const FacilityScreen({super.key, required this.facility});
  final Facility facility;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تفاصيل المرفق')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Container(
          height: 170,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF0FC),
            borderRadius: BorderRadius.circular(28),
          ),
          child: const Center(
            child: SizedBox(
              width: 150,
              height: 145,
              child: CustomPaint(painter: FacilityArt()),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          facility.type,
          style: const TextStyle(color: primary, fontSize: 12),
        ),
        const SizedBox(height: 7),
        Text(
          facility.name,
          style: const TextStyle(
            fontSize: 24,
            height: 1.4,
            color: navy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 18),
        _InfoSection(
          title: 'عن المرفق',
          child: Text(
            facility.description,
            style: const TextStyle(color: muted, height: 1.9),
          ),
        ),
        const SizedBox(height: 14),
        _InfoSection(
          title: 'الموقع وأوقات العمل',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: primary,
                    size: 19,
                  ),
                  const SizedBox(width: 9),
                  Expanded(child: Text(facility.address)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.schedule_rounded, color: primary, size: 19),
                  const SizedBox(width: 9),
                  Expanded(child: Text(facility.hours)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _InfoSection(
          title: 'التخصصات المتاحة',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: facility.specialties
                .map(
                  (s) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDF2FD),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      s,
                      style: const TextStyle(color: primary, fontSize: 12),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'هذه نسخة تصميم ببيانات تجريبية. ستُضاف المواعيد والخريطة بعد اعتماد الواجهات.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    ),
  );
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(23),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: navy,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class Crescent extends StatelessWidget {
  const Crescent({super.key});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _CrescentPainter());
}

class _CrescentPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final outer = Path()..addOval(Offset.zero & size);
    final inner = Path()
      ..addOval(
        Rect.fromLTWH(
          size.width * .31,
          -size.height * .1,
          size.width * .9,
          size.height * .9,
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, inner),
      Paint()..color = primary,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Decorative building illustration. No real facility or medical cross is depicted.
class FacilityArt extends CustomPainter {
  const FacilityArt({this.hero = false});
  final bool hero;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 140);
    final paint = Paint();
    void box(double x, double y, double w, double h, Color c, [double r = 4]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        paint..color = c,
      );
    }

    canvas.drawOval(
      const Rect.fromLTWH(7, 115, 106, 13),
      paint..color = (hero ? Colors.black : primary).withValues(alpha: .08),
    );
    box(
      10,
      74,
      35,
      44,
      hero ? const Color(0xFFB9CEF8) : const Color(0xFFBED0EF),
    );
    box(
      77,
      63,
      32,
      55,
      hero ? const Color(0xFFC9D9F7) : const Color(0xFFD5E1F6),
    );
    box(32, 35, 56, 83, hero ? const Color(0xFFF4F7FF) : Colors.white, 6);
    box(29, 32, 62, 7, const Color(0xFFDDE7FB), 3);
    for (final x in [43.0, 62.0]) {
      for (final y in [65.0, 83.0]) {
        box(x, y, 11, 10, const Color(0xFF8DADE7), 2);
      }
    }
    for (final y in [86.0, 101.0]) {
      box(18, y, 10, 7, const Color(0xFF8AA8DB), 2);
    }
    for (final y in [78.0, 93.0]) {
      box(91, y, 9, 7, const Color(0xFF9BB6E7), 2);
    }
    box(50, 102, 20, 17, const Color(0xFF678CD5), 3);
    final moon = Path()..addOval(const Rect.fromLTWH(52, 44, 14, 14));
    final cutout = Path()..addOval(const Rect.fromLTWH(57, 41, 13, 13));
    canvas.drawPath(
      Path.combine(PathOperation.difference, moon, cutout),
      paint..color = primary,
    );
    box(4, 111, 9, 9, const Color(0xFF87BCAF), 4);
    canvas.drawCircle(
      const Offset(9, 104),
      9,
      paint..color = const Color(0xFFA5D1BE),
    );
    canvas.drawCircle(
      const Offset(103, 51),
      15,
      paint..color = hero ? const Color(0xFFFFF2BA) : const Color(0xFFFBEDD1),
    );
    canvas.drawCircle(
      const Offset(105, 49),
      6,
      paint..color = hero ? const Color(0xFFD8B66B) : const Color(0xFFD8BD88),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FacilityArt oldDelegate) =>
      oldDelegate.hero != hero;
}
