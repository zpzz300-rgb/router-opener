class SavedRouter {
  final String id;
  final String name;
  final String ip;
  final String brand;
  final String adminUser;
  final String adminPass;
  final String wifiSsid;
  final String wifiPass;
  final String clientName;
  final String lineUser;
  final String notes;
  final String updatedAt;

  SavedRouter({
    required this.id,
    required this.name,
    required this.ip,
    this.brand = 'WE / ZTE',
    this.adminUser = 'admin',
    this.adminPass = '',
    this.wifiSsid = '',
    this.wifiPass = '',
    this.clientName = '',
    this.lineUser = '',
    this.notes = '',
    this.updatedAt = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ip': ip,
        'brand': brand,
        'adminUser': adminUser,
        'adminPass': adminPass,
        'wifiSsid': wifiSsid,
        'wifiPass': wifiPass,
        'clientName': clientName,
        'lineUser': lineUser,
        'notes': notes,
        'updatedAt': updatedAt,
      };

  factory SavedRouter.fromJson(Map<String, dynamic> j) => SavedRouter(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'راوتر',
        ip: j['ip']?.toString() ?? '192.168.1.1',
        brand: j['brand']?.toString() ?? 'WE / ZTE',
        adminUser: j['adminUser']?.toString() ?? 'admin',
        adminPass: j['adminPass']?.toString() ?? '',
        wifiSsid: j['wifiSsid']?.toString() ?? '',
        wifiPass: j['wifiPass']?.toString() ?? '',
        clientName: j['clientName']?.toString() ?? '',
        lineUser: j['lineUser']?.toString() ?? '',
        notes: j['notes']?.toString() ?? '',
        updatedAt: j['updatedAt']?.toString() ?? '',
      );

  String toWifiQrPayload() {
    final s = wifiSsid.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final p = wifiPass.replaceAll(';', r'\;').replaceAll(':', r'\:');
    final enc = wifiPass.isEmpty ? 'nopass' : 'WPA';
    return 'WIFI:T:$enc;S:$s;P:$p;;';
  }
}

class NetworkDevice {
  final String ip;
  final String mac;
  final String hostname;
  final int latencyMs;
  final bool isGateway;
  final bool isSelf;
  final String customName;

  NetworkDevice({
    required this.ip,
    required this.mac,
    required this.hostname,
    required this.latencyMs,
    required this.isGateway,
    required this.isSelf,
    this.customName = '',
  });

  String get vendorHint {
    if (isGateway) return 'الراوتر الرئيسي';
    if (isSelf) return 'موبايلك الحالي';
    final m = mac.toUpperCase();
    if (m.isEmpty) return hostname.isNotEmpty ? hostname : 'جهاز متصل';
    const prefixes = {
      'F4:F5:D8': 'Google',
      'DC:A6:32': 'Raspberry Pi',
      'B8:27:EB': 'Raspberry Pi',
      '00:1A:79': 'TP-Link',
      '50:C7:BF': 'TP-Link',
      'C0:25:E9': 'TP-Link',
      'F8:1A:67': 'TP-Link',
      '28:6C:07': 'Xiaomi',
      '64:CC:2E': 'Xiaomi',
      '7C:1D:D9': 'Huawei',
      '00:E0:FC': 'Huawei',
      '3C:5A:B4': 'Google',
      'A4:83:E7': 'Apple',
      'F0:18:98': 'Apple',
      'BC:92:6B': 'Apple',
      '34:23:BA': 'Samsung',
      'CC:07:AB': 'Samsung',
      '8C:77:12': 'Samsung',
      '00:1E:58': 'D-Link',
      'C8:3A:35': 'Tenda',
      'E8:9F:80': 'ZTE',
    };
    if (m.length >= 8) {
      final p = m.substring(0, 8);
      if (prefixes.containsKey(p)) return prefixes[p]!;
    }
    return hostname.isNotEmpty ? hostname : 'جهاز متصل';
  }
}

class BlockedEntry {
  final String mac;
  final String ip;
  final String label;
  final String blockedAt;

  BlockedEntry({
    required this.mac,
    required this.ip,
    required this.label,
    required this.blockedAt,
  });

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'ip': ip,
        'label': label,
        'blockedAt': blockedAt,
      };

  factory BlockedEntry.fromJson(Map<String, dynamic> j) => BlockedEntry(
        mac: j['mac']?.toString() ?? '',
        ip: j['ip']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        blockedAt: j['blockedAt']?.toString() ?? '',
      );
}

class UpgradeIdea {
  final int number;
  final String title;
  final String category;
  final String description;
  final bool implemented;

  const UpgradeIdea({
    required this.number,
    required this.title,
    required this.category,
    required this.description,
    required this.implemented,
  });
}

const List<UpgradeIdea> kFiftyUpgrades = [
  UpgradeIdea(number: 1, title: 'محرك تشفير TLS 1.0/1.1/1.2 مدمج', category: 'الاتصال', description: 'فتح الراوترات القديمة مثل ZTE/WE بدون خطأ ERR_SSL_VERSION_OR_CIPHER_MISMATCH.', implemented: true),
  UpgradeIdea(number: 2, title: 'تجاوز Legacy Renegotiation', category: 'الاتصال', description: 'حل مشكلة توقف التصفح مع سيرفرات ZTE Mini Web Server 2005.', implemented: true),
  UpgradeIdea(number: 3, title: 'توجيه الواي فاي المباشر مع باقة الموبايل', category: 'الاتصال', description: 'فتح الراوتر على الواي فاي حتى بدون إنترنت أثناء عمل باقة الهاتف.', implemented: true),
  UpgradeIdea(number: 4, title: 'اكتشاف IP البوابة التلقائي', category: 'الاتصال', description: 'قراءة Gateway IP تلقائياً بمجرد فتح التطبيق.', implemented: true),
  UpgradeIdea(number: 5, title: 'أزرار عناوين سريعة للراوترات', category: 'الاتصال', description: 'اختصارات 192.168.1.1 و 192.168.0.1 و 192.168.1.254 و 192.168.8.1.', implemented: true),
  UpgradeIdea(number: 6, title: 'التحديث الذاتي من GitHub في الخلفية', category: 'التحديثات', description: 'فحص الإصدارات وتحميل ملف APK الجديد أوتوماتيكياً في ثوانٍ.', implemented: true),
  UpgradeIdea(number: 7, title: 'مؤشر الدائرة الحمراء وزرار حدّث الآن', category: 'التحديثات', description: 'دائرة حمراء واضحة مع نسبة التحميل وتثبيت فوري بضغطة زر.', implemented: true),
  UpgradeIdea(number: 8, title: 'عرض رقم الإصدار ورقم التحديث', category: 'التحديثات', description: 'إظهار v2.0.0 ورقم البناء في الشريط العلوي دائماً.', implemented: true),
  UpgradeIdea(number: 9, title: 'باركود QR ولينك التحميل والمشاركة', category: 'التحديثات', description: 'توليد باركود للتحميل المباشر ونسخ رابط المتصفح وGitHub.', implemented: true),
  UpgradeIdea(number: 10, title: 'نسخة مخصصة للتجار والفنيين', category: 'التجار', description: 'إصدار مستقل للتجار مع حافظة عملاء وتوليد بطاقات وكلمات سر.', implemented: true),
  UpgradeIdea(number: 11, title: 'خزنة حفظ الراوترات وكلمات السر', category: 'الخزنة', description: 'حفظ اسم الراوتر وIP وبيانات الدخول وباسورد الواي فاي لكل موقع.', implemented: true),
  UpgradeIdea(number: 12, title: 'ملء تلقائي لبيانات الدخول في المتصفح', category: 'الخزنة', description: 'حقن اسم المستخدم وكلمة المرور داخل صفحة الراوتر بضغطة واحدة.', implemented: true),
  UpgradeIdea(number: 13, title: 'توليد باركود QR لشبكة الواي فاي', category: 'الباركود', description: 'باركود قياسي للاتصال بالواي فاي بمسحة كاميرا بدون كتابة الباسورد.', implemented: true),
  UpgradeIdea(number: 14, title: 'ماسح الباركود بالكاميرا', category: 'الباركود', description: 'قراءة باركود الواي فاي أو استيكر الراوتر وحفظه مباشرة في الخزنة.', implemented: true),
  UpgradeIdea(number: 15, title: 'فحص الأجهزة المتصلة بالشبكة', category: 'الشبكة والحظر', description: 'مسح سريع لـ 254 IP واكتشاف الأجهزة النشطة وزمن الاستجابة.', implemented: true),
  UpgradeIdea(number: 16, title: 'تمييز الراوتر وموبايلك تلقائياً', category: 'الشبكة والحظر', description: 'توضيح البوابة الرئيسية وهاتفك الحالي في قائمة المتصلين.', implemented: true),
  UpgradeIdea(number: 17, title: 'معرفة نوع/ماركة الجهاز عبر MAC', category: 'الشبكة والحظر', description: 'تخمين الشركة المصنعة (Apple, Samsung, Xiaomi, TP-Link...) عند توفر الـ MAC.', implemented: true),
  UpgradeIdea(number: 18, title: 'تسمية مخصصة للأجهزة المتصلة', category: 'الشبكة والحظر', description: 'إعطاء اسم مميز لكل جهاز (موبايل أحمد، شاشة، لابتوب) وحفظه.', implemented: true),
  UpgradeIdea(number: 19, title: 'قائمة سجل الحظر ونسخ MAC السريع', category: 'الشبكة والحظر', description: 'نسخ عنوان MAC أو IP بضغطة وإضافته لقائمة المحظورين.', implemented: true),
  UpgradeIdea(number: 20, title: 'دليل واختصارات حظر الأجهزة في الراوتر', category: 'الشبكة والحظر', description: 'روابط ومسارات مباشرة لقائمة MAC Filter حسب نوع الراوتر.', implemented: true),
  UpgradeIdea(number: 21, title: 'قياس سرعة التحميل والـ Ping الحقيقي', category: 'السرعة', description: 'اختبار فعلي لسرعة الإنترنت وزمن الاستجابة من الموبايل.', implemented: true),
  UpgradeIdea(number: 22, title: 'حاسبة تحديد وتوزيع السرعة QoS', category: 'السرعة', description: 'حساب الحد الأقصى المناسب لكل مستخدم بالكيلوبت والميجابايت.', implemented: true),
  UpgradeIdea(number: 23, title: 'حاسبة استهلاك الباقة الشهرية', category: 'السرعة', description: 'معرفة كم يكفي الجيجابايت بناءً على السرعة المحددة.', implemented: true),
  UpgradeIdea(number: 24, title: 'قائمة إرشادية لتحديد السرعة في WE/ZTE', category: 'السرعة', description: 'خطوات تقليل طاقة البث وتحديد سرعة الواي فاي داخل الراوتر.', implemented: true),
  UpgradeIdea(number: 25, title: 'مؤشر قوة إشارة الواي فاي dBm وسرعة الربط', category: 'الشبكة والحظر', description: 'عرض جودة الإشارة والتردد 2.4/5GHz وسرعة الربط بالميجا.', implemented: true),
  UpgradeIdea(number: 26, title: 'تصدير واستيراد نسخة احتياطية JSON', category: 'الخزنة', description: 'حفظ ومشاركة كل الراوترات المحفوظة واستعادتها على أي موبايل.', implemented: true),
  UpgradeIdea(number: 27, title: 'مشاركة بيانات الراوتر برسالة واتساب جاهزة', category: 'التجار', description: 'صانع رسالة جاهزة للعميل تشمل الشبكة والباسورد ولينك التطبيق.', implemented: true),
  UpgradeIdea(number: 28, title: 'مولد كلمات سر قوية للواي فاي والأدمن', category: 'الأمان', description: 'توليد باسوردات عشوائية قوية آمنة بضغطة واحدة.', implemented: true),
  UpgradeIdea(number: 29, title: 'اختصار فحص وتكبير الصفحة داخل المتصفح', category: 'الاتصال', description: 'دعم Pinch-to-Zoom وتنبيهات JavaScript وزر الرجوع والتحديث.', implemented: true),
  UpgradeIdea(number: 30, title: 'التبديل السريع بين الوضع العادي ووضع التجار', category: 'التجار', description: 'تخصيص الواجهة والأدوات حسب احتياج الفني أو المستخدم.', implemented: true),
  UpgradeIdea(number: 31, title: 'دعم الاتصال المباشر برواتر TP-Link و D-Link عبر HTTP', category: 'الاتصال', description: 'اكتشاف تلقائي للبروتوكول سواء HTTP أو HTTPS.', implemented: true),
  UpgradeIdea(number: 32, title: 'فحص أمان شبكة الواي فاي ونصائح WPS', category: 'الأمان', description: 'تنبيه لتعطيل ثغرة WPS وتغيير باسورد الأدمن الافتراضي.', implemented: true),
  UpgradeIdea(number: 33, title: 'البحث الفوري داخل خزنة الراوترات', category: 'الخزنة', description: 'تصفية الراوترات باسم العميل أو المكان أو الـ IP.', implemented: true),
  UpgradeIdea(number: 34, title: 'حفظ اشتراك الخط الأرضي @tedata.net.eg', category: 'الخزنة', description: 'تخزين اسم مستخدم خط الإنترنت الأرضي بجانب باسورد الواي فاي.', implemented: true),
  UpgradeIdea(number: 35, title: 'توثيق مفتاح التوقيع الدائم للتحديثات', category: 'التحديثات', description: 'تحديث سلس فوق النسخة القديمة بدون الحاجة لحذف التطبيق.', implemented: true),
  UpgradeIdea(number: 36, title: 'قراءة سرعة خط الـ DSL القصوى (Attainable Rate)', category: 'السرعة', description: 'استخراج قراءات التشويش SNR وجودة الخط تلقائياً من صفحة ZTE.', implemented: false),
  UpgradeIdea(number: 37, title: 'حظر جهاز بضغطة واحدة عبر API الراوترات المدعومة', category: 'الشبكة والحظر', description: 'إرسال أمر الحظر لراوترات ZTE H108N و H168N و TP-Link آلياً.', implemented: false),
  UpgradeIdea(number: 38, title: 'إعادة تشغيل الراوتر بضغطة واحدة (1-Tap Reboot)', category: 'الاتصال', description: 'تنفيذ Reboot مباشرة بدون التنقل بين القوائم.', implemented: false),
  UpgradeIdea(number: 39, title: 'تنبيه فوري عند دخول جهاز غريب جديد', category: 'الشبكة والحظر', description: 'خدمة مراقبة دورية ترسل إشعاراً عند اتصال جهاز غير معروف.', implemented: false),
  UpgradeIdea(number: 40, title: 'جدار ناري مبسط وجدولة وقت فصل الواي فاي للأطفال', category: 'الأمان', description: 'تفعيل Parental Control وجدولة أوقات التشغيل والإيقاف.', implemented: false),
  UpgradeIdea(number: 41, title: 'محلل قنوات الواي فاي (Wi-Fi Channel Analyzer)', category: 'السرعة', description: 'اختيار أقل قناة مزدحمة لرفع استقرار الشبكة وسرعتها.', implemented: false),
  UpgradeIdea(number: 42, title: 'دعم شبكة الضيوف (Guest Wi-Fi) بسرعة محدودة', category: 'التجار', description: 'تفعيل شبكة ضيوف معزولة عن الأجهزة الرئيسية بسرعة محددة.', implemented: false),
  UpgradeIdea(number: 43, title: 'تشفير الخزنة ببصمة الإصبع أو PIN', category: 'الأمان', description: 'قفل كلمات سر العملاء والراوترات بالبصمة الحيوية.', implemented: false),
  UpgradeIdea(number: 44, title: 'مزامنة سحابية مشفرة لخزنة التجار', category: 'التجار', description: 'استرجاع بيانات راوترات العملاء تلقائياً عند تغيير الهاتف.', implemented: false),
  UpgradeIdea(number: 45, title: 'طباعة ملصق QR حراري لبيانات الواي فاي (Xprinter)', category: 'التجار', description: 'ربط مباشر بطابعات الملصقات الحرارية لطباعة باسورد الراوتر للعملاء.', implemented: false),
  UpgradeIdea(number: 46, title: 'تتبع مواعيد تجديد باقات العملاء للتجار', category: 'التجار', description: 'تنبيهات بموعد اشتراك كل عميل وسجل التحصيل.', implemented: false),
  UpgradeIdea(number: 47, title: 'تغيير DNS الراوتر تلقائياً لحجب الإعلانات والمواقع الضارة', category: 'الأمان', description: 'تطبيق Cloudflare Family أو AdGuard DNS بضغطة زر.', implemented: false),
  UpgradeIdea(number: 48, title: 'اختبار فحص البورتات المفتوحة (Port Forwarding Check)', category: 'الأمان', description: 'التأكد من أمان الراوتر وعدم فتح منافذ خطيرة على الإنترنت.', implemented: false),
  UpgradeIdea(number: 49, title: 'تحويل الهاتف لمكرر ومراقب استقرار البينج للألعاب', category: 'السرعة', description: 'رسم بياني حي لثبات البينج وفقدان الحزم Packet Loss.', implemented: false),
  UpgradeIdea(number: 50, title: 'تعديل واجهة الراوتر المظلمة وإخفاء القوائم المعقدة', category: 'الاتصال', description: 'عرض لوحة تحكم مبسطة بالعربي فوق صفحة الراوتر الأصلية.', implemented: false),
];
