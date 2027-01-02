import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'services.dart';
import 'app_update.dart';
import 'app_network_image.dart';
import 'admin_page.dart';
import 'add_property_page.dart';

const teal = Color(0xff0f6658);
const gold = Color(0xffd6b66a);
const ink = Color(0xff173f38);
const background = Color(0xfff4f7f5);
const nightBackground = Color(0xff0e1b19);
const nightCard = Color(0xff162b27);
const nightSurface = Color(0xff1b3530);
const nightChip = Color(0xff21453d);
const nightBorder = Color(0xff2b4943);
const nightText = Color(0xfff1f7f5);
const nightMutedText = Color(0xffb2c5bf);
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://akzpiodzpkerdnccwlhw.supabase.co',
);
const supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_bfMcXspVaWyiCgvHQuD5Hw_JR-VRb2c',
);
const authRedirectUri = 'aqarak://auth-callback';
bool supabaseInitialized = false;
String? supabaseInitializationError;
Future<void> supabaseReady = Future<void>.value();

String friendlyNetworkError(Object error) {
  final details = error.toString().toLowerCase();
  if (details.contains('failed host lookup') ||
      details.contains('socketexception') ||
      details.contains('network is unreachable') ||
      details.contains('connection timed out')) {
    return 'تعذر الاتصال بخدمة العقارات. تحقق من اتصال الإنترنت، وأوقف VPN أو جرّب شبكة أخرى، ثم اضغط «إعادة المحاولة».';
  }
  if (details.contains('authsessionmissing') ||
      details.contains('invalid flow state') ||
      details.contains('otp_expired') ||
      details.contains('token has expired')) {
    return 'انتهت صلاحية رابط التأكيد أو الاستعادة. اطلب رسالة جديدة وافتح أحدث رابط.';
  }
  if (details.contains('401') || details.contains('unauthorized')) {
    return 'تعذر المصادقة مع خدمة العقارات. تحقق من إعدادات الاتصال ثم أعد المحاولة.';
  }
  if (details.contains('invalid login credentials') ||
      details.contains('invalid credentials')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة. تحقق من البيانات وحاول مرة أخرى.';
  }
  if (details.contains('email not confirmed') ||
      details.contains('email_not_confirmed')) {
    return 'يجب تأكيد البريد الإلكتروني من الرسالة المرسلة إليك قبل تسجيل الدخول.';
  }
  if (details.contains('user already registered') ||
      details.contains('already been registered') ||
      details.contains('email_exists')) {
    return 'هذا البريد مسجل مسبقًا. استخدم تسجيل الدخول أو استعادة كلمة المرور.';
  }
  if (details.contains('invalid email') ||
      details.contains('email address is invalid') ||
      details.contains('unable to validate email')) {
    return 'صيغة البريد الإلكتروني غير صحيحة. راجع العنوان ثم حاول مرة أخرى.';
  }
  if (details.contains('password should be at least') ||
      details.contains('password is too short') ||
      details.contains('weak_password')) {
    return 'كلمة المرور قصيرة. اختر كلمة مرور أطول ثم أعد المحاولة.';
  }
  if (details.contains('signup is disabled') ||
      details.contains('signups not allowed') ||
      details.contains('email provider is disabled')) {
    return 'التسجيل بالبريد غير مفعّل حاليًا. يرجى التواصل مع إدارة التطبيق.';
  }
  if (details.contains('rate limit') ||
      details.contains('email rate limit') ||
      details.contains('too many requests')) {
    return 'تم طلب رسائل كثيرة خلال وقت قصير. انتظر قليلًا ثم حاول مجددًا.';
  }
  if (details.contains('database error saving new user') ||
      details.contains('error saving user') ||
      details.contains('trigger')) {
    return 'تعذر حفظ الحساب في قاعدة البيانات. يرجى إبلاغ إدارة التطبيق بفحص إعدادات Supabase.';
  }
  return 'حدث خطأ مؤقت. تحقق من الاتصال وإعدادات التسجيل ثم حاول مرة أخرى.';
}

String offerLabel(Property property) {
  final text = '${property.title} ${property.description ?? ''}'.toLowerCase();
  if (text.contains('بداعي السفر') || text.contains('للسفر')) {
    return 'بيع بداعي السفر';
  }
  if (text.contains('للضرورة') || text.contains('ضرورة')) return 'للضرورة';
  if (text.contains('لقطة') ||
      text.contains('خصم') ||
      text.contains('تخفيض') ||
      text.contains('فرصة')) {
    return 'عقار لقطة';
  }
  if (text.contains('مميز') || text.contains('فاخر')) return 'عقار مميز';
  return 'عرض جديد';
}

String propertyTypeLabel(String value) => switch (value) {
  'house' => 'منزل',
  'basement' => 'قبو',
  'land' => 'أرض',
  'shop' => 'محل تجاري',
  'villa_farm' => 'فيلا / مزرعة',
  'under_construction' => 'قيد الإنشاء',
  'apartment' => 'شقة',
  _ => 'عقار',
};

String propertyCardSummary(Property property) =>
    property.description?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';

/// رابط المشاركة العام للمنشور. يمكن تغيير النطاق عند تجهيز صفحة المعاينة
/// العامة، بينما يبقى معرّف العقار ثابتًا ولا يتم نسخ بياناته داخل الرابط.
const propertyShareBaseUrl = 'https://akaraqana.com/property';

String propertyShareUrl(Property property) =>
    '$propertyShareBaseUrl/${Uri.encodeComponent(property.id)}';

String propertyShareText(Property property) {
  final location = property.city?.trim();
  final area = property.area == null
      ? null
      : '${property.area!.toStringAsFixed(0)} م²';
  final deal = property.type == DealType.rent ? 'إيجار' : 'بيع';
  return [
    '${propertyTypeLabel(property.propertyType)} $deal: ${property.title}',
    if (location != null && location.isNotEmpty) 'الموقع: $location',
    if (area != null) 'المساحة: $area',
    'السعر: ${formatPropertyPrice(property)}',
    'النوع: ${propertyTypeLabel(property.propertyType)}',
    '',
    'شاهد التفاصيل والصور:',
    propertyShareUrl(property),
  ].join('\n');
}

String syriaWhatsAppNumber(String value) {
  var digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.startsWith('0')) digits = '963${digits.substring(1)}';
  if (!digits.startsWith('963') && digits.startsWith('9')) {
    digits = '963$digits';
  }
  return digits;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  supabaseReady = _initializeSupabase();
  unawaited(supabaseReady);
  runApp(const AqaratApp());
}

Future<void> _initializeSupabase() async {
  try {
    if (supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty) {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
      ).timeout(const Duration(seconds: 8));
      supabaseInitialized = true;
    }
  } catch (error) {
    supabaseInitializationError = error.toString();
  }
}

class AqaratApp extends StatefulWidget {
  const AqaratApp({super.key});

  @override
  State<AqaratApp> createState() => _AqaratAppState();
}

class _AqaratAppState extends State<AqaratApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<dynamic>? _authStateSubscription;
  bool darkMode = false;
  bool _recoveryPageOpen = false;
  bool _updateDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    if (supabaseInitialized) {
      _authStateSubscription = supabase.auth.onAuthStateChange.listen((state) {
        if (state.event == AuthChangeEvent.passwordRecovery) {
          _openPasswordRecovery();
        }
      });
      _scheduleUpdateCheck();
    } else {
      unawaited(_waitForSupabase());
    }
  }

  Future<void> _waitForSupabase() async {
    await supabaseReady;
    if (!mounted || !supabaseInitialized) return;
    _authStateSubscription = supabase.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _openPasswordRecovery();
      }
    });
    setState(() {});
    _scheduleUpdateCheck();
  }

  void _scheduleUpdateCheck() {
    if (_updateDialogOpen) return;
    _updateDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final navigatorContext = _navigatorKey.currentContext;
      if (!mounted || navigatorContext == null) {
        _updateDialogOpen = false;
        return;
      }
      await const AppUpdateService().showUpdateIfAvailable(navigatorContext);
      _updateDialogOpen = false;
    });
  }

  void _openPasswordRecovery() {
    if (_recoveryPageOpen) return;
    _recoveryPageOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final navigator = _navigatorKey.currentState;
      if (!mounted || navigator == null) {
        _recoveryPageOpen = false;
        return;
      }
      await navigator.push<void>(
        MaterialPageRoute<void>(builder: (_) => const PasswordRecoveryPage()),
      );
      _recoveryPageOpen = false;
    });
  }

  @override
  void dispose() {
    unawaited(_authStateSubscription?.cancel());
    super.dispose();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => darkMode = prefs.getBool('dark_mode') ?? false);
  }

  Future<void> _toggleTheme() async {
    setState(() => darkMode = !darkMode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', darkMode);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigatorKey,
    debugShowCheckedModeBanner: false,
    title: 'عقارك عنا',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: Color(0xff0f6658),
        secondary: Color(0xffd6b66a),
        surface: Colors.white,
        onSurface: Color(0xff173f38),
        outline: Color(0xffd6e4df),
        outlineVariant: Color(0xffe3ece9),
      ),
      scaffoldBackgroundColor: Color(0xfff4f7f5),
      cardColor: Colors.white,
      dividerColor: Color(0xffe3ece9),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xffe3ece9)),
        ),
      ),
      fontFamily: 'Tajawal',
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xff58c7a7),
        onPrimary: Color(0xff08221c),
        secondary: Color(0xffe3c477),
        surface: Color(0xff162b27),
        surfaceContainerHighest: Color(0xff1b3530),
        onSurface: Color(0xfff1f7f5),
        outline: Color(0xff2b4943),
        outlineVariant: Color(0xff355950),
      ),
      scaffoldBackgroundColor: nightBackground,
      cardColor: nightCard,
      dividerColor: nightBorder,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: nightSurface,
        border: OutlineInputBorder(borderSide: BorderSide(color: nightBorder)),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: nightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xff58c7a7), width: 1.5),
        ),
        hintStyle: TextStyle(color: nightMutedText),
      ),
      fontFamily: 'Tajawal',
    ),
    themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
    builder: (context, child) =>
        Directionality(textDirection: .rtl, child: child ?? const SizedBox()),
    home: HomePage(isDarkMode: darkMode, onToggleTheme: _toggleTheme),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({
    required this.isDarkMode,
    required this.onToggleTheme,
    super.key,
  });
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final search = TextEditingController();
  String? filter;
  num? minPrice;
  num? maxPrice;
  int? minRooms;
  num? minArea;
  String propertyType = 'all';
  String sort = 'newest';
  final Set<String> localFavorites = <String>{};
  List<Property> properties = const [];
  List<Property> newOffers = const [];
  List<PaidAd> paidAds = const [];
  Profile? profile;
  bool loading = false;
  String error = '';

  bool get configured => supabaseInitialized;

  @override
  void initState() {
    super.initState();
    unawaited(_startInitialLoad());
  }

  Future<void> _startInitialLoad() async {
    await supabaseReady;
    if (!mounted || !configured) return;
    await Future.wait([_loadProfile(), _load()]);
  }

  Future<void> _loadProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;
    try {
      profile = await fetchProfile(user.id);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      properties = await fetchProperties(
        query: search.text,
        type: filter == null
            ? null
            : (filter == 'rent' ? DealType.rent : DealType.sale),
        minPrice: minPrice,
        maxPrice: maxPrice,
        minRooms: minRooms,
        minArea: minArea,
        propertyType: propertyType,
        sort: sort,
      );
      await _refreshNotifications();
      await _loadPaidAds();
    } catch (e) {
      error = friendlyNetworkError(e);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadPaidAds() async {
    try {
      final loaded = await fetchActivePaidAds();
      if (mounted) setState(() => paidAds = loaded);
    } catch (_) {
      // الشريط اختياري ولا يمنع تصفح العقارات عند عدم تطبيق ترقية الإعلانات.
    }
  }

  Future<void> _openPaidAd(PaidAd ad) async {
    try {
      await recordPaidAdClick(ad.id);
    } catch (_) {}
    final uri = Uri.tryParse(ad.targetUrl.trim());
    if (uri == null || uri.scheme.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('رابط الإعلان غير صالح.')));
      }
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر فتح رابط الإعلان على هذا الجهاز.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر فتح رابط الإعلان على هذا الجهاز.'),
          ),
        );
      }
    }
  }

  Future<void> _refreshNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('offers_last_seen_at');
    if (saved == null) {
      await prefs.setString(
        'offers_last_seen_at',
        DateTime.now().toIso8601String(),
      );
      if (mounted) setState(() => newOffers = const []);
      return;
    }
    final lastSeen = DateTime.tryParse(saved);
    final fresh = properties.where((property) {
      final created = property.createdAt;
      return created != null && lastSeen != null && created.isAfter(lastSeen);
    }).toList();
    if (mounted) setState(() => newOffers = fresh);
  }

  Future<void> _openNotifications() async {
    final offers = [...newOffers];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Directionality(
          textDirection: .rtl,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: offers.isEmpty
                ? const Center(child: Text('لا توجد عروض جديدة حالياً.'))
                : ListView(
                    children: [
                      const Text(
                        'إشعارات العروض',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...offers.map(
                        (property) => ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xfff4f7f5),
                            child: Icon(
                              Icons.notifications_active_outlined,
                              color: teal,
                            ),
                          ),
                          title: Text(property.title),
                          subtitle: Text(offerLabel(property)),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              this.context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PropertyPage(property: property),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'offers_last_seen_at',
      DateTime.now().toIso8601String(),
    );
    if (mounted) setState(() => newOffers = const []);
  }

  Future<void> _openAuth() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AuthPage()),
    );
    _loadProfile();
  }

  Future<void> _openAddProperty() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddPropertyPage()),
    );
    if (mounted) _load();
  }

  Future<void> _openFilters() async {
    final minPriceController = TextEditingController(
      text: minPrice?.toString() ?? '',
    );
    final maxPriceController = TextEditingController(
      text: maxPrice?.toString() ?? '',
    );
    final roomsController = TextEditingController(
      text: minRooms?.toString() ?? '',
    );
    final areaController = TextEditingController(
      text: minArea?.toString() ?? '',
    );
    var selectedPropertyType = propertyType;
    var selectedSort = sort;
    final applied = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('فلترة متقدمة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedPropertyType,
                decoration: const InputDecoration(labelText: 'نوع العقار'),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('كل الأنواع')),
                  DropdownMenuItem(value: 'apartment', child: Text('شقة')),
                  DropdownMenuItem(value: 'villa', child: Text('فيلا')),
                  DropdownMenuItem(value: 'farm', child: Text('مزرعة')),
                  DropdownMenuItem(
                    value: 'villa_farm',
                    child: Text('فلل ومزارع'),
                  ),
                  DropdownMenuItem(value: 'house', child: Text('منزل / بيت')),
                  DropdownMenuItem(value: 'land', child: Text('أرض')),
                  DropdownMenuItem(value: 'shop', child: Text('محل')),
                  DropdownMenuItem(
                    value: 'under_construction',
                    child: Text('قيد الإنشاء'),
                  ),
                  DropdownMenuItem(value: 'office', child: Text('مكتب')),
                  DropdownMenuItem(value: 'warehouse', child: Text('مستودع')),
                  DropdownMenuItem(value: 'other', child: Text('أخرى')),
                ],
                onChanged: (value) => selectedPropertyType = value ?? 'all',
              ),
              DropdownButtonFormField<String>(
                initialValue: selectedSort,
                decoration: const InputDecoration(labelText: 'ترتيب النتائج'),
                items: const [
                  DropdownMenuItem(value: 'newest', child: Text('الأحدث')),
                  DropdownMenuItem(value: 'cheapest', child: Text('الأرخص')),
                ],
                onChanged: (value) => selectedSort = value ?? 'newest',
              ),
              TextField(
                controller: minPriceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'أقل سعر'),
              ),
              TextField(
                controller: maxPriceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'أعلى سعر'),
              ),
              TextField(
                controller: roomsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'أقل عدد غرف'),
              ),
              TextField(
                controller: areaController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'أقل مساحة'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              minPrice = null;
              maxPrice = null;
              minRooms = null;
              minArea = null;
              propertyType = 'all';
              sort = 'newest';
              Navigator.pop(context, true);
            },
            child: const Text('مسح الفلاتر'),
          ),
          FilledButton(
            onPressed: () {
              minPrice = num.tryParse(minPriceController.text.trim());
              maxPrice = num.tryParse(maxPriceController.text.trim());
              minRooms = int.tryParse(roomsController.text.trim());
              minArea = num.tryParse(areaController.text.trim());
              propertyType = selectedPropertyType;
              sort = selectedSort;
              Navigator.pop(context, true);
            },
            child: const Text('تطبيق'),
          ),
        ],
      ),
    );
    minPriceController.dispose();
    maxPriceController.dispose();
    roomsController.dispose();
    areaController.dispose();
    if (applied == true) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 64,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      elevation: 0,
      title: const Text(
        'عقارك عنا',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink),
      ),
      actions: [
        IconButton(
          tooltip: 'المفضلة',
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FavoritesPage()),
            );
            _load();
          },
          icon: const Icon(Icons.favorite_border, color: teal),
        ),
        IconButton(
          tooltip: widget.isDarkMode ? 'الوضع النهاري' : 'الوضع الليلي',
          onPressed: widget.onToggleTheme,
          icon: Icon(
            widget.isDarkMode
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            color: teal,
          ),
        ),
        if (configured)
          Stack(
            children: [
              IconButton(
                onPressed: _openNotifications,
                icon: const Icon(Icons.notifications_none, color: teal),
              ),
              if (newOffers.isNotEmpty)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${newOffers.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
            ],
          ),
        if (profile?.isAdmin == true)
          IconButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminPage()),
              );
              _load();
            },
            icon: const Icon(Icons.admin_panel_settings_outlined, color: teal),
          ),
        if (configured && supabase.auth.currentSession != null)
          IconButton(
            onPressed: () async {
              await supabase.auth.signOut();
              setState(() => profile = null);
            },
            icon: const Icon(Icons.logout, color: teal),
          )
        else
          TextButton(
            onPressed: _openAuth,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              minimumSize: const Size(0, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: const Text(
              'تسجيل دخول',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          _PaidAdsStrip(
            ads: paidAds,
            onTap: _openPaidAd,
            onAddProperty: _openAddProperty,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'ابحث بالعنوان أو المدينة',
              prefixIcon: const Icon(Icons.search, color: teal),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        search.clear();
                        _load();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: Theme.of(context).inputDecorationTheme.fillColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _CategoryTabs(
            selected: propertyType,
            onSelected: (value) {
              setState(() => propertyType = value);
              _load();
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [('الكل', null), ('بيع', 'sale'), ('إيجار', 'rent')]
                .map(
                  (item) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(item.$1),
                        selected: filter == item.$2,
                        onSelected: (_) {
                          setState(() => filter = item.$2);
                          _load();
                        },
                        selectedColor: teal,
                        labelStyle: TextStyle(
                          color: filter == item.$2 ? Colors.white : teal,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _openFilters,
              icon: const Icon(Icons.tune, color: teal),
              label: Text(
                minPrice != null ||
                        maxPrice != null ||
                        minRooms != null ||
                        minArea != null
                    ? 'الفلاتر مفعّلة'
                    : 'فلترة بالسعر والغرف والمساحة',
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (!configured)
            const _StateBox(
              title: 'ربط Supabase مؤجل',
              message: 'مرّر SUPABASE_URL وSUPABASE_ANON_KEY عند التشغيل لعرض العقارات الحقيقية.',
            ),
          if (configured && loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(50),
                child: CircularProgressIndicator(color: teal),
              ),
            ),
          if (configured && !loading && error.isNotEmpty)
            _StateBox(
              title: 'تعذّر تحميل العقارات',
              message: error,
              action: TextButton(
                onPressed: _load,
                child: const Text('إعادة المحاولة'),
              ),
            ),
          if (configured && !loading && error.isEmpty && properties.isEmpty)
            const _StateBox(
              title: 'لا توجد عروض حالياً',
              message: 'جرّب تغيير كلمات البحث أو نوع العرض.',
            ),
          if (configured && !loading && error.isEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 620 ? 3 : 2;
                final gap = 12.0;
                final cardWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: properties
                      .map(
                        (property) => SizedBox(
                          width: cardWidth,
                          child: PropertyCard(
                            property: property,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PropertyPage(property: property),
                              ),
                            ),
                            isFavorite: localFavorites.contains(property.id),
                            onFavorite: () => setState(() {
                              if (!localFavorites.add(property.id)) {
                                localFavorites.remove(property.id);
                              }
                            }),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          const SizedBox(height: 18),
          const _DesignerCredit(),
        ],
      ),
    ),
  );
}

class _PaidAdsStrip extends StatefulWidget {
  const _PaidAdsStrip({
    required this.ads,
    required this.onTap,
    required this.onAddProperty,
  });
  final List<PaidAd> ads;
  final ValueChanged<PaidAd> onTap;
  final VoidCallback onAddProperty;

  @override
  State<_PaidAdsStrip> createState() => _PaidAdsStripState();
}

class _PaidAdsStripState extends State<_PaidAdsStrip> {
  final controller = ScrollController();
  Timer? timer;
  int startAttempt = 0;

  @override
  void initState() {
    super.initState();
    _scheduleAutoScroll();
  }

  @override
  void didUpdateWidget(covariant _PaidAdsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ads.length != widget.ads.length ||
        oldWidget.ads.map((ad) => ad.id).join() !=
            widget.ads.map((ad) => ad.id).join()) {
      _stopAutoScroll();
      _scheduleAutoScroll();
    }
  }

  void _scheduleAutoScroll() {
    final attempt = ++startAttempt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || attempt != startAttempt) return;
      _startAutoScrollIfReady();
    });
  }

  void _startAutoScrollIfReady() {
    if (!mounted || !controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      // Images and asynchronously-built ad cards may need another frame.
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        if (mounted) _startAutoScrollIfReady();
      });
      return;
    }
    if (timer != null) return;
    controller.jumpTo(position.maxScrollExtent);
    timer = Timer.periodic(const Duration(milliseconds: 45), (_) {
      if (!mounted || !controller.hasClients) return;
      final max = controller.position.maxScrollExtent;
      if (max <= 0) return;
      final next = controller.offset - 1.0;
      controller.jumpTo(next <= 0 ? max : next);
    });
  }

  void _stopAutoScroll() {
    timer?.cancel();
    timer = null;
  }

  @override
  void dispose() {
    _stopAutoScroll();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cardWidth = (constraints.maxWidth * .86).clamp(248.0, 320.0);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'إعلانات مميزة',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              TextButton.icon(
                onPressed: widget.onAddProperty,
                icon: const Icon(Icons.add, size: 18, color: teal),
                label: const Text('إضافة عقار'),
                style: TextButton.styleFrom(
                  foregroundColor: teal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 36),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.ads.isNotEmpty)
            SizedBox(
              height: 88,
              child: ListView.separated(
              scrollDirection: Axis.horizontal,
              reverse: false,
              controller: controller,
              itemCount: widget.ads.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final ad = widget.ads[index];
                return SizedBox(
                  width: cardWidth,
                  height: 88,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => widget.onTap(ad),
                    child: Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      clipBehavior: Clip.antiAlias,
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      child: Row(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text(
                                    'إعلان مدفوع',
                                    style: TextStyle(
                                      color: teal,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if ((ad.description ?? '').isNotEmpty)
                                    Text(
                                      ad.description!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xff58736d),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  Text(
                                    ad.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      color: ink,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 86,
                            height: double.infinity,
                            child: ad.imageUrl == null || ad.imageUrl!.isEmpty
                                ? const ColoredBox(
                                    color: Color(0xffc8e7df),
                                    child: Icon(
                                      Icons.campaign_outlined,
                                      color: teal,
                                      size: 32,
                                    ),
                                  )
                                : AppNetworkImage(
                                    url: ad.imageUrl!,
                                    preferThumbnail: true,
                                    fit: BoxFit.cover,
                                    cacheWidth: 184,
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
        ],
      );
    },
  );
}

class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.selected, required this.onSelected});
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children:
          const [
            ('all', 'الكل'),
            ('land', 'أراضي'),
            ('under_construction', 'قيد الإنشاء'),
            ('villa_farm', 'فلل ومزارع'),
            ('house', 'منازل وبيوت'),
            ('shop', 'محلات'),
          ].map((item) {
            final value = item.$1;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(item.$2),
                selected: selected == value,
                onSelected: (_) => onSelected(value),
                selectedColor: teal,
                labelStyle: TextStyle(
                  color: selected == value ? Colors.white : teal,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }).toList(),
    ),
  );
}

class _DesignerCredit extends StatelessWidget {
  const _DesignerCredit();

  Future<void> _open(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          const Text(
            'تصميم وبرمجة محمد عبده عوض',
            textAlign: TextAlign.center,
            style: TextStyle(color: ink, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          TextButton.icon(
            onPressed: () => _open(Uri.parse('mailto:kenan.awad@gmail.com')),
            icon: const Icon(Icons.email_outlined, color: teal),
            label: const Text('kenan.awad@gmail.com'),
          ),
          TextButton.icon(
            onPressed: () => _open(Uri.parse('https://wa.me/963957372006')),
            icon: const Icon(Icons.chat_outlined, color: teal),
            label: const Text('واتساب: 0957372006'),
          ),
        ],
      ),
    ),
  );
}

class PropertyCard extends StatelessWidget {
  const PropertyCard({
    required this.property,
    required this.onTap,
    this.isFavorite = false,
    this.onFavorite,
    super.key,
  });
  final Property property;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deal = property.type == DealType.rent ? 'إيجار' : 'بيع';
    final details = [
      if (property.city?.trim().isNotEmpty == true) property.city!.trim(),
      if (property.area != null) '${property.area!.toStringAsFixed(0)} م²',
      if (property.rooms != null) '${property.rooms} غرف',
    ].join(' • ');
    final featured = property.isFeatured || property.oldPrice != null;

    return Card(
      margin: EdgeInsets.zero,
      color: theme.cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1.12,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  property.images.isEmpty
                      ? ColoredBox(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.home_work_outlined,
                            color: teal,
                            size: 40,
                          ),
                        )
                      : AppNetworkImage(
                          url: property.images.first,
                          preferThumbnail: true,
                          fit: BoxFit.cover,
                          cacheWidth: 480,
                        ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: featured ? gold : teal,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        featured ? 'مميز' : propertyTypeLabel(property.propertyType),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 7,
                    left: 7,
                    child: Material(
                      color: theme.cardColor.withAlpha(235),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                        onPressed: onFavorite,
                        iconSize: 19,
                        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: isFavorite ? gold : teal,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(145),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        child: Text(
                          deal,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    property.title,
                    textDirection: .rtl,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      details,
                      textDirection: .rtl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xff66736f),
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      formatPropertyPrice(property),
                      textDirection: .rtl,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.2,
                        color: teal,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${property.viewsCount}',
                        style: const TextStyle(
                          color: Color(0xff66736f),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.visibility_outlined,
                        size: 14,
                        color: Color(0xff66736f),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  List<Property> properties = const [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      properties = supabaseInitialized
          ? await fetchFavoriteProperties()
          : const [];
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _openAuth() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AuthPage()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = supabaseInitialized && supabase.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('المفضلة'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: loading
            ? const Center(child: CircularProgressIndicator(color: teal))
            : error != null
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _StateBox(title: 'تعذر تحميل المفضلة', message: error!),
                ],
              )
            : !signedIn
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _StateBox(
                    title: 'سجّل الدخول لحفظ المفضلة',
                    message: 'يمكنك تصفح العقارات كزائر، ثم تسجيل الدخول للاحتفاظ بقائمتك على أجهزتك.',
                    action: FilledButton(
                      onPressed: _openAuth,
                      child: const Text('تسجيل الدخول'),
                    ),
                  ),
                ],
              )
            : properties.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  _StateBox(
                    title: 'لا توجد عقارات مفضلة',
                    message: 'اضغط رمز القلب في صفحة أي عقار ليظهر هنا لاحقًا.',
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                itemCount: properties.length,
                itemBuilder: (_, index) {
                  final property = properties[index];
                  return PropertyCard(
                    property: property,
                    isFavorite: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PropertyPage(property: property),
                      ),
                    ).then((_) => _load()),
                  );
                },
              ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Theme.of(context).dividerColor),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          textDirection: .rtl,
          style: const TextStyle(
            color: Color(0xff526864),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 5),
        Icon(icon, size: 16, color: teal),
      ],
    ),
  );
}

class PropertyPage extends StatefulWidget {
  const PropertyPage({required this.property, super.key});
  final Property property;
  @override
  State<PropertyPage> createState() => _PropertyPageState();
}

class _PropertyPageState extends State<PropertyPage> {
  ({List<PropertyReaction> reactions, List<PropertyComment> comments})? data;
  final comment = TextEditingController();
  String? message;
  bool reacting = false;

  @override
  void initState() {
    super.initState();
    recordPropertyView(widget.property.id).catchError((_) {});
    _load();
  }

  Future<void> _load() async {
    try {
      data = await fetchInteractions(widget.property.id);
      if (mounted) setState(() {});
    } catch (e) {
      message = e.toString();
      if (mounted) setState(() {});
    }
  }

  Future<void> _react(ReactionType type, [String? emoji]) async {
    if (reacting) return;
    setState(() {
      reacting = true;
      message = null;
    });
    try {
      await toggleReaction(
        propertyId: widget.property.id,
        type: type,
        emoji: emoji,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              type == ReactionType.emoji
                  ? 'تم تسجيل تفاعلك $emoji'
                  : type == ReactionType.like
                  ? 'تم تسجيل الإعجاب'
                  : 'تم تحديث المفضلة',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => message = e.toString().replaceFirst('Exception: ', ''));
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message!)));
      }
    } finally {
      if (mounted) setState(() => reacting = false);
    }
  }

  Future<void> _contact(String scheme) async {
    final phone = widget.property.contactPhone?.trim() ?? '';
    if (phone.isEmpty) {
      setState(() => message = 'لا يوجد رقم تواصل لهذا العقار.');
      return;
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final target = scheme == 'whatsapp'
        ? Uri.parse('https://wa.me/${syriaWhatsAppNumber(digits)}')
        : Uri.parse('tel:$digits');
    if (!await launchUrl(target, mode: LaunchMode.externalApplication)) {
      setState(() => message = 'تعذر فتح تطبيق التواصل على الجهاز.');
    }
  }

  Future<void> _openMap() async {
    final latitude = widget.property.latitude;
    final longitude = widget.property.longitude;
    if (latitude == null || longitude == null) {
      setState(() => message = 'لم تتم إضافة موقع هذا العقار بعد.');
      return;
    }
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      setState(() => message = 'تعذر فتح الخرائط على الجهاز.');
    }
  }

  Future<void> _shareProperty() async {
    await SharePlus.instance.share(
      ShareParams(text: propertyShareText(widget.property)),
    );
  }

  Future<void> _reportComment(PropertyComment item) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الإبلاغ عن التعليق'),
        content: TextField(
          controller: reason,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'اذكر سبب الإبلاغ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, reason.text.trim().length >= 3),
            child: const Text('إبلاغ'),
          ),
        ],
      ),
    );
    final value = reason.text.trim();
    reason.dispose();
    if (confirmed != true) return;
    try {
      await reportComment(item.id, value);
      if (mounted) setState(() => message = 'تم إرسال البلاغ للمراجعة.');
    } catch (e) {
      if (mounted) setState(() => message = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    final comments = data?.comments ?? const <PropertyComment>[];
    final isFavorite =
        data?.reactions.any(
          (reaction) => reaction.type == ReactionType.favorite,
        ) ??
        false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل العقار'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Stack(
            children: [
              if (p.images.isNotEmpty)
                SizedBox(
                  height: 300,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: PageView(
                      children: p.images
                          .map(
                            (url) => AppNetworkImage(
                              url: url,
                              fit: BoxFit.cover,
                              cacheWidth: 1080,
                            ),
                          )
                          .toList(),
                    ),
                  ),
                )
              else
                Container(
                  height: 260,
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.home_work_outlined,
                      color: teal,
                      size: 76,
                    ),
                  ),
                ),
              Positioned(
                top: 14,
                right: 14,
                child: Material(
                  color: Theme.of(context).cardColor.withAlpha(235),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: isFavorite
                        ? 'إزالة من المفضلة'
                        : 'إضافة إلى المفضلة',
                    onPressed: reacting
                        ? null
                        : () => _react(ReactionType.favorite),
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? gold : ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                propertyTypeLabel(p.propertyType),
                style: const TextStyle(
                  color: teal,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    formatPropertyPrice(p),
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: .rtl,
                    style: const TextStyle(
                      fontSize: 19,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: teal,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.sell_outlined, color: teal, size: 22),
              ],
            ),
          ),
          if (p.oldPrice != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                formatPrice(p.oldPrice!, p.currency),
                style: const TextStyle(
                  color: Color(0xff788783),
                  decoration: TextDecoration.lineThrough,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              if ((p.city ?? '').trim().isNotEmpty)
                _DetailChip(icon: Icons.location_on_outlined, label: p.city!),
              _DetailChip(
                icon: p.type == DealType.rent
                    ? Icons.key_outlined
                    : Icons.sell_outlined,
                label: p.type == DealType.rent ? 'إيجار' : 'بيع',
              ),
              if (p.area != null)
                _DetailChip(
                  icon: Icons.square_foot,
                  label: '${p.area!.toStringAsFixed(0)} م²',
                ),
              if (p.rooms != null)
                _DetailChip(icon: Icons.bed_outlined, label: '${p.rooms} غرف'),
              _DetailChip(
                icon: Icons.visibility_outlined,
                label: '${p.viewsCount + 1} مشاهدة',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            p.title,
            textAlign: TextAlign.right,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            color: const Color(0xfff4f7f5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Text(
                p.description ?? 'لا يوجد وصف.',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  height: 1.7,
                  color: Color(0xff526864),
                  fontSize: 15,
                ),
              ),
            ),
          ),
          if ((p.contactPhone ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _contact('call'),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('اتصال'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _contact('whatsapp'),
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('واتساب'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xff1b9b59),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _shareProperty,
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('مشاركة'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              if (p.latitude != null && p.longitude != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openMap,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('الخرائط'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 2,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _react(ReactionType.like),
                    icon: const Icon(Icons.thumb_up_alt_outlined),
                    label: Text(
                      'إعجاب ${data?.reactions.where((r) => r.type == ReactionType.like).length ?? 0}',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: reacting
                        ? null
                        : () => _react(ReactionType.favorite),
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? gold : null,
                    ),
                    label: const Text('مفضلة'),
                  ),
                  ...['👍', '❤️', '😂', '😮'].map(
                    (emoji) => IconButton(
                      onPressed: reacting
                          ? null
                          : () => _react(ReactionType.emoji, emoji),
                      icon: Text(emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 32),
          const SizedBox(height: 18),
          const Text(
            'التعليقات',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: comment,
            maxLength: 500,
            decoration: InputDecoration(
              hintText: 'اكتب تعليقاً',
              suffixIcon: IconButton(
                onPressed: () async {
                  await addComment(p.id, comment.text);
                  comment.clear();
                  _load();
                },
                icon: const Icon(Icons.send, color: teal),
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          if (message != null)
            Text(message!, style: const TextStyle(color: Colors.red)),
          ...comments.map(
            (c) => ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(c.body),
              subtitle: Text(
                DateFormat('yyyy-MM-dd').format(c.createdAt ?? DateTime.now()),
              ),
              trailing: supabase.auth.currentSession == null
                  ? null
                  : IconButton(
                      tooltip: 'إبلاغ',
                      onPressed: () => _reportComment(c),
                      icon: const Icon(
                        Icons.flag_outlined,
                        color: Colors.redAccent,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final formKey = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  bool register = false;
  bool busy = false;
  bool showPassword = false;
  bool needsEmailConfirmation = false;
  String? error;
  String? successMessage;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    setState(() {
      busy = true;
      error = null;
      successMessage = null;
    });
    try {
      if (register) {
        final response = await supabase.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          emailRedirectTo: authRedirectUri,
          data: {'full_name': name.text.trim()},
        );
        if (response.session == null) {
          if (!mounted) return;
          setState(() {
            register = false;
            needsEmailConfirmation = true;
            successMessage = 'تم استلام طلب التسجيل. إذا كان البريد جديدًا، راجع الوارد والرسائل غير المرغوب فيها لفتح رابط التأكيد، ثم سجّل الدخول.';
          });
          return;
        }
      } else {
        await supabase.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = friendlyNetworkError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resendConfirmation() async {
    final address = email.text.trim();
    if (address.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(
        () =>
            error = 'اكتب بريدًا إلكترونيًا صحيحًا لإعادة إرسال رابط التأكيد.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
      successMessage = null;
    });
    try {
      await supabase.auth.resend(
        type: OtpType.signup,
        email: address,
        emailRedirectTo: authRedirectUri,
      );
      if (mounted) {
        setState(
          () => successMessage = 'تمت إعادة إرسال رابط التأكيد إلى $address.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyNetworkError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resetPassword() async {
    final address = email.text.trim();
    if (address.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => error = 'اكتب بريدًا إلكترونيًا صحيحًا أولاً.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
      successMessage = null;
    });
    try {
      await supabase.auth.resetPasswordForEmail(
        address,
        redirectTo: authRedirectUri,
      );
      if (mounted) {
        setState(
          () => successMessage = 'تم إرسال رابط استعادة كلمة المرور إلى بريدك.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = friendlyNetworkError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(register ? 'إنشاء حساب' : 'تسجيل الدخول'),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      elevation: 0,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (needsEmailConfirmation && successMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: teal.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: teal.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.mark_email_read_outlined, color: teal),
                      const SizedBox(width: 10),
                      Expanded(child: Text(successMessage!)),
                    ],
                  ),
                ),
              if (register)
                TextFormField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'الاسم الكامل',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'اكتب اسمك الكامل.'
                      : null,
                ),
              if (register) const SizedBox(height: 12),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textDirection: ui.TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final address = value?.trim() ?? '';
                  if (address.isEmpty) return 'اكتب بريدك الإلكتروني.';
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                      .hasMatch(address)) {
                    return 'تحقق من صيغة البريد الإلكتروني.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: password,
                obscureText: !showPassword,
                autofillHints: register
                    ? const [AutofillHints.newPassword]
                    : const [AutofillHints.password],
                decoration:
                    const InputDecoration(
                      labelText: 'كلمة المرور',
                      border: OutlineInputBorder(),
                    ).copyWith(
                      suffixIcon: IconButton(
                        tooltip: showPassword
                            ? 'إخفاء كلمة المرور'
                            : 'إظهار كلمة المرور',
                        onPressed: () =>
                            setState(() => showPassword = !showPassword),
                        icon: Icon(
                          showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                validator: (value) {
                  final secret = value ?? '';
                  if (secret.isEmpty) return 'اكتب كلمة المرور.';
                  if (register && secret.length < 6) {
                    return 'يجب ألا تقل كلمة المرور عن 6 أحرف.';
                  }
                  return null;
                },
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              if (successMessage != null && !needsEmailConfirmation)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    successMessage!,
                    style: const TextStyle(color: teal),
                  ),
                ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: busy ? null : submit,
                style: FilledButton.styleFrom(backgroundColor: teal),
                child: Text(
                  busy
                      ? 'جارٍ التنفيذ...'
                      : register
                      ? 'إنشاء الحساب'
                      : 'دخول',
                ),
              ),
              if (needsEmailConfirmation && !register)
                TextButton.icon(
                  onPressed: busy ? null : resendConfirmation,
                  icon: const Icon(Icons.mark_email_unread_outlined),
                  label: const Text('إعادة إرسال رابط التأكيد'),
                ),
              if (!register)
                TextButton(
                  onPressed: busy ? null : resetPassword,
                  child: const Text('نسيت كلمة المرور؟ استعادة الحساب'),
                ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        register = !register;
                        needsEmailConfirmation = false;
                        error = null;
                        successMessage = null;
                      }),
                child: Text(
                  register
                      ? 'لديك حساب؟ تسجيل الدخول'
                      : 'مستخدم جديد؟ إنشاء حساب',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({super.key});

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final formKey = GlobalKey<FormState>();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool busy = false;
  bool completed = false;
  bool showPassword = false;
  String? error;

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> updatePassword() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await supabase.auth.updateUser(UserAttributes(password: password.text));
      if (mounted) setState(() => completed = true);
    } catch (e) {
      if (mounted) setState(() => error = friendlyNetworkError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تعيين كلمة مرور جديدة')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: completed
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: teal,
                      size: 56,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'تم تحديث كلمة المرور بنجاح. يمكنك الآن العودة إلى التطبيق وتسجيل الدخول.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () =>
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst),
                      style: FilledButton.styleFrom(backgroundColor: teal),
                      child: const Text('العودة إلى التطبيق'),
                    ),
                  ],
                ),
              )
            : Form(
                key: formKey,
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Text(
                      'أدخل كلمة مرور جديدة لحسابك.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: password,
                      obscureText: !showPassword,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration:
                          const InputDecoration(
                            labelText: 'كلمة المرور الجديدة',
                            border: OutlineInputBorder(),
                          ).copyWith(
                            suffixIcon: IconButton(
                              tooltip: showPassword
                                  ? 'إخفاء كلمة المرور'
                                  : 'إظهار كلمة المرور',
                              onPressed: () =>
                                  setState(() => showPassword = !showPassword),
                              icon: Icon(
                                showPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                      validator: (value) {
                        if ((value ?? '').length < 6) {
                          return 'يجب ألا تقل كلمة المرور عن 6 أحرف.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirmation,
                      obscureText: !showPassword,
                      decoration: const InputDecoration(
                        labelText: 'تأكيد كلمة المرور',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) => value != password.text
                          ? 'كلمتا المرور غير متطابقتين.'
                          : null,
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: busy ? null : updatePassword,
                      style: FilledButton.styleFrom(backgroundColor: teal),
                      child: Text(busy ? 'جارٍ التحديث...' : 'حفظ كلمة المرور'),
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}

class _StateBox extends StatelessWidget {
  const _StateBox({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.home_work_outlined, color: teal, size: 42),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: ink,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(color: Color(0xff73837f), height: 1.5),
            textAlign: TextAlign.center,
          ),
          ?action,
        ],
      ),
    ),
  );
}
