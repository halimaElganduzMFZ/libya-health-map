import 'dart:convert';
import 'dart:io';

class Facility {
  const Facility({
    required this.id,
    required this.name,
    required this.type,
    required this.address,
    required this.hours,
    required this.description,
    required this.specialties,
    this.phone,
    this.mapsUrl,
    this.email,
    this.otherPhones = const [],
    this.sourceSummary,
    this.hasDoctorSchedule = true,
    this.services = const [],
    this.latitude,
    this.longitude,
    this.coordinatesVerified = false,
  });
  final int id;
  final String name, type, address, hours, description;
  final List<String> specialties;
  final String? phone, mapsUrl, email, sourceSummary;
  final List<String> otherPhones;
  final bool hasDoctorSchedule;
  final List<String> services;
  final double? latitude, longitude;
  final bool coordinatesVerified;
  bool get isMultispecialty =>
      (type == 'مستشفى' || type == 'مصحة') && specialties.length > 1;
  factory Facility.fromJson(Map<String, dynamic> json) => Facility(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String,
    type: json['type'] as String,
    address: json['address'] as String,
    hours: json['hours'] as String,
    description: json['description'] as String,
    specialties: List<String>.from(json['specialties'] as List),
    phone: json['phone'] as String?,
    mapsUrl: json['maps_url'] as String?,
    email: json['email'] as String?,
    sourceSummary: json['source_summary'] as String?,
    otherPhones: List<String>.from(json['other_phones'] as List? ?? const []),
    hasDoctorSchedule: json['has_doctor_schedule'] as bool? ?? true,
    services: List<String>.from(json['services'] as List? ?? const []),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    coordinatesVerified: json['coordinates_verified'] as bool? ?? false,
  );
}

class DirectoryRepository {
  // Session favorites survive navigation between specialty lists.
  static final favoriteIds = <int>{};
  static const demo = bool.fromEnvironment('DEMO_MODE', defaultValue: true);
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
  Future<List<Facility>> load() async {
    if (demo) return demoFacilities;
    final json = await getJson('/facilities');
    return (json['data'] as List)
        .map((item) => Facility.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<Map<String, dynamic>> getJson(String path) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client
          .getUrl(Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path'))
          .timeout(const Duration(seconds: 15));
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200) {
        throw const HttpException('Directory unavailable');
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      return jsonDecode(body) as Map<String, dynamic>;
    } finally {
      client.close(force: true);
    }
  }
}

const demoFacilities = [
  alBasarFacility,
  alHikmaFacility,
  alphaFacility,
  hakimFacility,
  Facility(
    id: 1,
    name: 'مستشفى النور التجريبي',
    type: 'مستشفى',
    address: 'مصراتة • عنوان تجريبي',
    hours: 'غير معتمدة بعد',
    description: 'سجل تجريبي لاختبار تصميم الدليل، ولا يمثل مرفقًا حقيقيًا أو خدمة متاحة.',
    specialties: [
      'القلب',
      'الباطنة',
      'الأطفال',
      'العيون',
      'الجلدية',
      'العظام والكسور',
      'الجهاز الهضمي',
      'الكلى',
      'الأورام',
    ],
  ),
  Facility(
    id: 2,
    name: 'مركز العافية التجريبي',
    type: 'مركز صحي',
    address: 'مصراتة • عنوان تجريبي',
    hours: 'غير معتمدة بعد',
    description: 'سجل تجريبي لعرض معلومات المركز والتخصصات. ستُضاف البيانات المتحقق منها لاحقًا.',
    specialties: ['طب الأسرة', 'الأطفال', 'التجميل', 'العلاج الطبيعي'],
  ),
  Facility(
    id: 4,
    name: 'مختبر التحاليل التجريبي',
    type: 'مختبر',
    address: 'مصراتة • عنوان تجريبي',
    hours: 'غير معتمدة بعد',
    description: 'مثال توضيحي لخدمات المختبر، لا يمثل مختبرًا حقيقيًا.',
    specialties: ['المختبرات الطبية'],
  ),
  Facility(
    id: 3,
    name: 'عيادة الابتسامة التجريبية',
    type: 'عيادة',
    address: 'مصراتة • عنوان تجريبي',
    hours: 'غير معتمدة بعد',
    description: 'بيانات توضيحية لاختبار البحث والتصنيف وصفحة المرفق.',
    specialties: ['الأسنان'],
  ),
];

const alBasarFacility = Facility(
  id: 1001,
  name: 'مصحة البصر لطب وجراحة العيون',
  type: 'مصحة',
  address: 'مصراتة – القوشي، الدائري الثاني، مقابل مكتب التقويم والقياس',
  hours: 'حسب الإعلان: من 9 صباحًا إلى 10 ليلًا، والخميس والجمعة حتى 8 مساءً',
  description: 'بيانات من إعلان المصحة والصور التي أرسلها المستخدم في 18 أكتوبر 2026. يرجى الاتصال لتأكيد المواعيد.',
  specialties: ['العيون'],
  phone: '0923304078',
  mapsUrl: 'https://maps.app.goo.gl/DXRR8QXDWKS77mim6',
  latitude: 32.3680375,
  longitude: 15.088390625,
  sourceSummary: 'مصدر البيانات: صور إعلان المصحة المرسلة في 18 أكتوبر 2026. إعلان الأحد مؤرخ؛ بقية الأيام نمط أسبوعي غير مؤرخ يحتاج تأكيدًا بالاتصال. أوقات الانتهاء غير مذكورة.',
);

const alHikmaFacility = Facility(
  id: 1002,
  name: 'مستشفى الحكمة',
  type: 'مستشفى',
  address: 'مصراتة – طريق الجزيرة المزدوج، على بعد 1.5 كم من كلية التمريض والعلوم الصحية',
  hours: 'ساعات الدوام الدقيقة غير مذكورة في الجداول المرسلة',
  description: 'مستشفى متعدد التخصصات. الجداول المنشورة من 12 إلى 18 أكتوبر 2026، بحسب الصور المرسلة من المستخدم.',
  specialties: [
    'النساء والولادة',
    'الأطفال',
    'العيون',
    'المسالك البولية',
    'الغدد الصماء والروماتيزم',
    'أمراض الدم',
    'جراحة الأوعية الدموية',
    'الجراحة العامة',
    'السكري',
    'الأنف والأذن والحنجرة',
    'السمع والاتزان',
    'الباطنة',
    'العظام والكسور',
    'الأسنان',
    'القلب',
    'المخ والأعصاب',
    'الطب النفسي',
    'الجهاز الهضمي',
    'الجلدية',
    'التغذية',
    'الأورام',
    'الكلى',
    'جراحة الوجه والفكين',
    'جراحة اليد والأطراف',
    'الأشعة والتصوير',
  ],
  phone: '0910333070',
  otherPhones: ['0919431000', '0919432000'],
  email: 'www.hikma.misurata@gmail.com',
  sourceSummary: 'حسب صور جداول المستشفى المؤرخة من 12 إلى 18 أكتوبر 2026. كل جدول يخص تاريخه فقط؛ الساعات الدقيقة غير مذكورة. اتصل بالمستشفى لتأكيد الحضور.',
);

const alphaFacility = Facility(
  id: 1003,
  name: 'مركز آلفا للعلاج الطبيعي وتشخيص الأمراض العصبية',
  type: 'مركز صحي',
  address:
      'مصراتة – عباد، الطريق الدائري الثالث، بالقرب من صندوق الضمان الاجتماعي',
  hours: 'العمل يوميًا حسب الإفادة؛ ساعات العمل غير محددة',
  description: 'بحسب الوصف المرسل: مركز للعلاج الطبيعي وإعادة التأهيل الحركي وتشخيص وعلاج الاضطرابات العصبية.',
  specialties: ['العلاج الطبيعي'],
  phone: '0922330550',
  mapsUrl: 'https://maps.app.goo.gl/xKbCA3bjciU1jcoQ8',
  latitude: 32.3876875,
  longitude: 15.080265625,
  sourceSummary: 'المعلومات من نص الصفحة الذي أرسله المستخدم في 18 أكتوبر 2026. لا تتوفر أسماء المعالجين أو جداول حضورهم. للاستفسار والحجز يرجى التواصل مع المركز.',
  hasDoctorSchedule: false,
  services: [
    'العلاج الطبيعي',
    'إعادة التأهيل الحركي',
    'تشخيص وعلاج الاضطرابات العصبية',
  ],
);

const hakimFacility = Facility(
  id: 1004,
  name: 'مشفى حكيم لطب الأسنان والجراحات التخصصية والتجميلية',
  type: 'مستشفى',
  address: 'مصراتة – شارع بنغازي',
  hours: 'الفترات حسب الصور؛ أسبوع عرض مرتب من 17 إلى 23 أكتوبر 2026',
  description: 'مرفق لطب الأسنان والجراحات التخصصية والتجميلية بحسب البيانات المرسلة من المستخدم.',
  specialties: ['الأسنان'],
  phone: '0919964600',
  otherPhones: ['0919964700'],
  email: 'info@2h-libya.ly',
  mapsUrl: 'https://www.bing.com/maps/default.aspx?where1=32.364461450948%2C15.098510002706',
  latitude: 32.364461450948,
  longitude: 15.098510002706,
  sourceSummary: 'بيانات من المستخدم في 18 أكتوبر 2026. إحداثيات مستخرجة من الرابط، ولم يُتحقق من مدخل المشفى. أُسندت الصور لأسبوع عرض من 17 إلى 23 أكتوبر 2026 بطلب المستخدم، وليست مواعيد مؤكدة من المشفى. الأربعاء والجمعة: لا تتوفر تفاصيل.',
);
