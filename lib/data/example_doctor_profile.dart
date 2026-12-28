/// Presentation fixtures only. Never stored as verified physician credentials.
class ExampleDoctorProfile {
  ExampleDoctorProfile(String name, this.specialty)
    : seed = _seed('$name|$specialty');
  final String specialty;
  final int seed;
  static int _seed(String value) =>
      value.runes.fold(17, (v, c) => (v * 31 + c) & 0x7fffffff);
  int get experience => 7 + seed % 14;
  int get consultationMinutes => [15, 20, 25, 30][seed % 4];
  String get degree => specialty == 'الأسنان'
      ? 'بكالوريوس طب وجراحة الأسنان'
      : 'بكالوريوس الطب والجراحة';
  String get qualification =>
      ['دبلوم تخصصي', 'ماجستير مهني', 'برنامج دراسات عليا'][seed % 3];
  String get approach => [
    'يركّز هذا الملف الافتراضي على الاستماع للمراجع وشرح خيارات المتابعة بلغة واضحة.',
    'نبذة للعرض: تقييم أولي منظّم، ومراجعة التاريخ الصحي، وخطة متابعة تناسب احتياجات المراجع.',
    'نبذة للعرض: الاهتمام بتجربة المراجع، وتوضيح خطوات الزيارة، ومتابعة التحسّن على مراحل.',
    'نموذج لملف مهني يجمع التقييم والمتابعة والتثقيف الصحي ضمن زيارة سهلة وواضحة.',
  ][seed % 4];
  List<String> get languages => seed.isEven
      ? ['العربية', 'الإنجليزية']
      : ['العربية', 'الإنجليزية', 'الإيطالية'];
  List<String> get interests => switch (specialty) {
    'الأسنان' => [
      'الفحص والعناية الوقائية',
      'الترميمات التجميلية',
      'متابعة صحة اللثة',
    ],
    'العيون' => ['فحص النظر', 'متابعة صحة العين', 'الفحوصات الدورية'],
    'الجلدية' => [
      'العناية بالبشرة',
      'تقييم المشكلات الجلدية',
      'المتابعة الدورية',
    ],
    'العظام والكسور' => [
      'تقييم الحركة والمفاصل',
      'متابعة الإصابات',
      'المتابعة بعد العلاج',
    ],
    'الأطفال' => ['متابعة النمو', 'الفحوصات الدورية', 'تثقيف الأسرة'],
    'الجهاز الهضمي' => [
      'تقييم الأعراض الهضمية',
      'الفحوصات والمتابعة',
      'التثقيف الصحي',
    ],
    _ => [
      'التقييم في تخصص $specialty',
      'مراجعة الفحوصات',
      'المتابعة والتثقيف الصحي',
    ],
  };
  List<String> get qualifications => [
    '$degree • ${2026 - experience}',
    '$qualification في $specialty • ${2030 - experience}',
    [
      'دورة في التواصل مع المراجعين',
      'تدريب في جودة الرعاية',
      'دورة في مهارات التقييم والمتابعة',
    ][seed % 3],
  ];
}
