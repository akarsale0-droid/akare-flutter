import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';
import 'services.dart';
import 'admin_page.dart';
import 'paid_ads_page.dart';

const teal = Color(0xff087f70);
const gold = Color(0xffd6b66a);
const ink = Color(0xff173f38);
const background = Color(0xffe3f2ee);
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

String friendlyNetworkError(Object error) {
  final details = error.toString().toLowerCase();
  if (details.contains('failed host lookup') ||
      details.contains('socketexception') ||
      details.contains('network is unreachable') ||
      details.contains('connection timed out')) {
    return 'تعذر الاتصال بخدمة العقارات. تحقق من اتصال الإنترنت، وأوقف VPN أو جرّب شبكة أخرى، ثم اضغط «إعادة المحاولة».';
  }
  if (details.contains('401') || details.contains('unauthorized')) {
    return 'تعذر المصادقة مع خدمة العقارات. تحقق من إعدادات الاتصال ثم أعد المحاولة.';
  }
  if (details.contains('invalid login credentials') ||
      details.contains('invalid credentials') ||
      details.contains('statuscode: 400') ||
      details.contains('status code: 400')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة. تحقق من البيانات وحاول مرة أخرى.';
  }
  if (details.contains('email not confirmed') ||
      details.contains('email_not_confirmed')) {
    return 'يجب تأكيد البريد الإلكتروني من الرسالة المرسلة إليك قبل تسجيل الدخول.';
  }
  if (details.contains('user already registered')) {
    return 'هذا البريد مسجل مسبقًا. استخدم تسجيل الدخول أو استعادة كلمة المرور.';
  }
  return 'حدث خطأ مؤقت. تحقق من الاتصال ثم اضغط «إعادة المحاولة».';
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

String propertyCardSummary(Property property) {
  final details = <String>[
    if (property.area != null) '${property.area!.toStringAsFixed(0)} م²',
    if (property.rooms != null) '${property.rooms} غرف',
  ];
  final description = property.description?.trim().replaceAll(
    RegExp(r'\s+'),
    ' ',
  );
  if (description != null && description.isNotEmpty) {
    details.add(description);
  }
  return details.join(' • ');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
  }
  runApp(const AqaratApp());
}

class AqaratApp extends StatefulWidget {
  const AqaratApp({super.key});

  @override
  State<AqaratApp> createState() => _AqaratAppState();
}

class _AqaratAppState extends State<AqaratApp> {
  bool darkMode = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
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
    debugShowCheckedModeBanner: false,
    title: 'عقارك عنا',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: Color(0xff087f70),
        secondary: Color(0xffd6b66a),
        surface: Colors.white,
        onSurface: Color(0xff173f38),
      ),
      scaffoldBackgroundColor: Color(0xffe3f2ee),
      cardColor: Colors.white,
      fontFamily: 'Arial',
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xff087f70),
        secondary: Color(0xffd6b66a),
        surface: Color(0xff092e2b),
        onSurface: Colors.white,
      ),
      scaffoldBackgroundColor: Color(0xff092e2b),
      cardColor: Colors.white,
      fontFamily: 'Arial',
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
  List<Property> properties = const [];
  List<Property> newOffers = const [];
  List<PaidAd> paidAds = const [];
  Profile? profile;
  bool loading = false;
  String error = '';

  bool get configured =>
      supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (configured) {
      _loadProfile();
      _load();
      _loadPaidAds();
    }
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
                            backgroundColor: Color(0xffe3f2ee),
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      elevation: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'اكتشف منزلك القادم',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.secondary,
            ),
          ),
          Text(
            'عقارك عنا',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
      bottom: paidAds.isEmpty
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(150),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: _PaidAdsStrip(ads: paidAds, onTap: _openPaidAd),
              ),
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
          IconButton(
            onPressed: _openAuth,
            icon: const Icon(Icons.login, color: teal),
          ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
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
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xffe3ece9)),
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
            ...properties.map(
              (property) => PropertyCard(
                property: property,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PropertyPage(property: property),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 18),
          const _DesignerCredit(),
        ],
      ),
    ),
  );
}

class _PaidAdsStrip extends StatefulWidget {
  const _PaidAdsStrip({required this.ads, required this.onTap});
  final List<PaidAd> ads;
  final ValueChanged<PaidAd> onTap;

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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      const Text(
        'إعلانات مميزة',
        style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 16),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 126,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          reverse: false,
          controller: controller,
          itemCount: widget.ads.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, index) {
            final ad = widget.ads[index];
            return SizedBox(
              width: 285,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => widget.onTap(ad),
                child: Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  clipBehavior: Clip.antiAlias,
                  color: const Color(0xffe5f4f0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'إعلان مدفوع',
                                style: TextStyle(
                                  color: teal,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ad.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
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
                              const SizedBox(height: 5),
                              Text(
                                'تواصل عبر ${platformLabel(ad.platform)}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: teal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 92,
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
                            : Image.network(
                                ad.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const ColoredBox(
                                  color: Color(0xffc8e7df),
                                  child: Icon(
                                    Icons.campaign_outlined,
                                    color: teal,
                                  ),
                                ),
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
    color: const Color(0xffeaf5f2),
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
            onPressed: () => _open(Uri.parse('https://wa.me/00963957372006')),
            icon: const Icon(Icons.chat_outlined, color: teal),
            label: const Text('واتساب: 00963957372006'),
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
    super.key,
  });
  final Property property;
  final VoidCallback onTap;
  final bool isFavorite;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xffe5eeeb)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          property.title,
                          textDirection: .rtl,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                      ),
                      if (isFavorite)
                        const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child: Icon(Icons.favorite, color: gold, size: 20),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(offerLabel(property)),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        color: property.isFeatured || property.oldPrice != null
                            ? gold
                            : teal,
                        fontWeight: FontWeight.bold,
                      ),
                      backgroundColor:
                          property.isFeatured || property.oldPrice != null
                          ? gold.withAlpha(45)
                          : const Color(0xffe3f2ee),
                      side: property.isFeatured || property.oldPrice != null
                          ? const BorderSide(color: gold)
                          : BorderSide.none,
                    ),
                  ),
                  if (property.isDemo)
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'بيانات تجريبية',
                        style: TextStyle(
                          color: Colors.deepPurple,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  const SizedBox(height: 7),
                  Text(
                    formatPrice(property.price, property.currency),
                    style: const TextStyle(
                      fontSize: 15,
                      color: teal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (property.oldPrice != null)
                    Text(
                      formatPrice(property.oldPrice!, property.currency),
                      style: const TextStyle(
                        color: Color(0xff788783),
                        decoration: TextDecoration.lineThrough,
                        fontSize: 11,
                      ),
                    ),
                  if (property.sold)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        property.type == DealType.rent ? 'مؤجر' : 'مباع',
                      ),
                      labelStyle: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                      ),
                      backgroundColor: const Color(0xff687773),
                    ),
                  const SizedBox(height: 5),
                  Text(
                    '${property.city ?? 'غير محدد'} • ${property.type == DealType.rent ? 'إيجار' : 'بيع'}',
                    textDirection: .rtl,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: Color(0xff788783),
                      fontSize: 12,
                    ),
                  ),
                  if (propertyCardSummary(property).isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      propertyCardSummary(property),
                      textDirection: .rtl,
                      textAlign: TextAlign.right,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xff526864),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 112,
              height: 100,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: property.images.isEmpty
                    ? Container(
                        color: const Color(0xffe3f2ee),
                        child: const Icon(
                          Icons.home_work_outlined,
                          color: teal,
                          size: 34,
                        ),
                      )
                    : Image.network(
                        property.images.first,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.image_not_supported_outlined,
                          color: teal,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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
      properties =
          supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty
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
    final signedIn =
        supabaseUrl.startsWith('https://') &&
        supabaseAnonKey.isNotEmpty &&
        supabase.auth.currentUser != null;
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
        ? Uri.parse('https://wa.me/${digits.replaceFirst('+', '')}')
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
    final p = widget.property;
    final text = [
      p.title,
      'السعر: ${formatPrice(p.price, p.currency)}',
      'النوع: ${p.propertyType}',
      if (p.city != null) 'المدينة: ${p.city}',
      if (p.contactPhone != null) 'التواصل: ${p.contactPhone}',
      'https://akzpiodzpkerdnccwlhw.supabase.co',
    ].join('\n');
    await SharePlus.instance.share(ShareParams(text: text));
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
        padding: const EdgeInsets.all(18),
        children: [
          if (p.images.isNotEmpty)
            SizedBox(
              height: 230,
              child: PageView(
                children: p.images
                    .map(
                      (url) => ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.network(url, fit: BoxFit.cover),
                      ),
                    )
                    .toList(),
              ),
            )
          else
            Container(
              height: 180,
              decoration: BoxDecoration(
                color: const Color(0xffe3f2ee),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.home_work_outlined,
                color: teal,
                size: 70,
              ),
            ),
          const SizedBox(height: 18),
          Text(
            p.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            formatPrice(p.price, p.currency),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: teal,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            p.description ?? 'لا يوجد وصف.',
            style: const TextStyle(height: 1.7, color: Color(0xff526864)),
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
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _shareProperty,
                icon: const Icon(Icons.share_outlined),
                label: const Text('مشاركة'),
              ),
              if (p.latitude != null && p.longitude != null)
                OutlinedButton.icon(
                  onPressed: _openMap,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('افتح في الخرائط'),
                ),
            ],
          ),
          const Divider(height: 32),
          Wrap(
            spacing: 8,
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
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  bool register = false;
  bool busy = false;
  bool showPassword = false;
  String? error;

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (register) {
        await supabase.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'full_name': name.text.trim()},
        );
      } else {
        await supabase.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => error = friendlyNetworkError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> resetPassword() async {
    final address = email.text.trim();
    if (address.isEmpty) {
      setState(() => error = 'اكتب بريدك الإلكتروني أولاً.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await supabase.auth.resetPasswordForEmail(address);
      setState(() => error = 'تم إرسال رابط استعادة كلمة المرور إلى بريدك.');
    } catch (e) {
      setState(() => error = friendlyNetworkError(e));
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
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (register)
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'الاسم الكامل',
                  border: OutlineInputBorder(),
                ),
              ),
            if (register) const SizedBox(height: 12),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: !showPassword,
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
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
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
            if (!register)
              TextButton(
                onPressed: busy ? null : resetPassword,
                child: const Text('نسيت كلمة المرور؟ استعادة الحساب'),
              ),
            TextButton(
              onPressed: () => setState(() => register = !register),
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
