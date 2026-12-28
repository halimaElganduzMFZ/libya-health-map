import 'package:flutter/material.dart';

import 'directory_screen.dart';
import 'advanced_search_screen.dart';
import '../widgets/brand_mark.dart';
import '../widgets/announcement_carousel.dart';

const categories = <(String, IconData)>[
  ('مصحات بكافة التخصصات', Icons.apartment_rounded),
  ('الأسنان', Icons.sentiment_satisfied_alt_rounded),
  ('العيون', Icons.visibility_outlined),
  ('الجلدية', Icons.water_drop_outlined),
  ('التجميل', Icons.auto_awesome_outlined),
  ('العظام والكسور', Icons.accessibility_new_rounded),
  ('العلاج الطبيعي', Icons.self_improvement_rounded),
  ('المختبرات الطبية', Icons.science_outlined),
  ('الجهاز الهضمي', Icons.restaurant_outlined),
  ('الكلى', Icons.water_outlined),
  ('الأورام', Icons.spa_outlined),
];

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      BrandMark(size: 26),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Libya Health',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 21,
                            color: navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.location_on_outlined,
                        size: 17,
                        color: primary,
                      ),
                      Text('مصراتة', style: TextStyle(color: muted)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'كيف نساعدك اليوم؟',
                    style: TextStyle(
                      fontSize: 27,
                      color: navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ابدأ باختيار التخصص المناسب لك',
                    style: TextStyle(color: muted, fontSize: 15),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const AdvancedSearchScreen(),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 17,
                          horizontal: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: const Icon(Icons.manage_search_rounded),
                      label: const Text('ابحث باسم الطبيب، المرفق أو الشارع'),
                    ),
                  ),
                  const AnnouncementCarousel(),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.route_outlined,
                          color: Colors.white,
                          size: 30,
                        ),
                        SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'من اختيار التخصص إلى الوصول للمرفق\nخطوة بخطوة مع دليلك الصحي',
                            style: TextStyle(color: Colors.white, height: 1.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'التصنيفات الرئيسية',
                    style: TextStyle(
                      fontSize: 18,
                      color: navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) => SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.crossAxisExtent > 600 ? 3 : 2,
                  mainAxisExtent: 160,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: categories.length,
                itemBuilder: (context, index) {
                  final category = categories[index];
                  return Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(23),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              DirectoryScreen(initialSpecialty: category.$1),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              backgroundColor: Color(
                                index.isEven ? 0xFFEDF2FD : 0xFFEAF5F3,
                              ),
                              child: category.$1 == 'الأسنان'
                                  ? const SizedBox.square(
                                      dimension: 24,
                                      child: CustomPaint(
                                        painter: ToothPainter(primary),
                                      ),
                                    )
                                  : Icon(category.$2, color: primary),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              category.$1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: navy,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const DirectoryScreen(),
                  ),
                ),
                icon: const Icon(Icons.search_rounded),
                label: const Text('البحث في جميع المرافق'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
