import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_network_image.dart';
import 'models.dart';
import 'property_editor_page.dart';
import 'comment_moderation_page.dart';
import 'paid_ads_page.dart';
import 'services.dart';

const adminTeal = Color(0xff087f70);
const adminInk = Color(0xff173f38);
const adminBackground = Color(0xffe3f2ee);

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  List<Property> properties = const [];
  Profile? profile;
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
      final user = supabase.auth.currentUser;
      profile = user == null ? null : await fetchProfile(user.id);
      properties = profile?.isAdmin == true
          ? await fetchProperties(includeUnpublished: true)
          : const [];
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _edit([Property? property]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PropertyEditorPage(property: property)),
    );
    if (changed == true) _load();
  }

  Future<void> _toggleSold(Property property) async {
    try {
      await updateSold(property.id, !property.sold);
      _load();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _togglePublished(Property property) async {
    try {
      await updatePublished(property.id, !property.isPublished);
      await _load();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _remove(Property property) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف العقار'),
        content: Text(
          'هل تريد حذف «${property.title}»؟ لا يمكن التراجع عن العملية.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await deleteProperty(property.id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تم حذف المنشور بنجاح.')));
      }
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _createDemo() async {
    try {
      final count = await createDemoProperties();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تمت إضافة $count عقارات تجريبية للعرض.')),
        );
      }
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _deleteDemo() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف البيانات التجريبية'),
        content: const Text(
          'سيتم حذف البيانات الموسومة «بيانات تجريبية» فقط. لا يمكن التراجع عن العملية، ولن تتأثر العقارات الحقيقية.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف البيانات التجريبية'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final count = await deleteDemoProperties();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حذف $count من البيانات التجريبية.')),
        );
      }
    } catch (e) {
      _showError(e.toString());
    }
  }

  void _showError(String text) {
    if (mounted) {
      final message = text.startsWith('Exception: ')
          ? text.substring('Exception: '.length)
          : text;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final denied = !loading && profile?.isAdmin != true;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: const Text(
          'لوحة الإدارة',
          style: TextStyle(color: adminInk, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'التعليقات والإعجابات',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CommentModerationPage()),
            ),
            icon: const Icon(Icons.rate_review_outlined, color: adminTeal),
          ),
          IconButton(
            tooltip: 'الإعلانات المدفوعة',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PaidAdsPage()),
            ),
            icon: const Icon(Icons.campaign_outlined, color: adminTeal),
          ),
          PopupMenuButton<String>(
            tooltip: 'البيانات التجريبية',
            icon: const Icon(Icons.science_outlined, color: adminTeal),
            onSelected: (value) async {
              if (value == 'create') await _createDemo();
              if (value == 'delete') await _deleteDemo();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'create',
                child: Text('إضافة بيانات تجريبية'),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('حذف البيانات التجريبية'),
              ),
            ],
          ),
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, color: adminTeal),
          ),
        ],
      ),
      floatingActionButton: !loading && !denied
          ? FloatingActionButton.extended(
              onPressed: () => _edit(),
              backgroundColor: adminTeal,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text(
                'إضافة عقار',
                style: TextStyle(color: Colors.white),
              ),
            )
          : null,
      body: loading
          ? const Center(child: CircularProgressIndicator(color: adminTeal))
          : denied
          ? const _AdminState(
              title: 'غير مصرح',
              message: 'هذه الصفحة متاحة للأدمن فقط.',
            )
          : error != null
          ? _AdminState(
              title: 'تعذر تحميل العقارات',
              message: error!,
              action: TextButton(
                onPressed: _load,
                child: const Text('إعادة المحاولة'),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  _SummaryCard(
                    count: properties.length,
                    views: properties.fold(0, (sum, p) => sum + p.viewsCount),
                    featured: properties.where((p) => p.isFeatured).length,
                  ),
                  const SizedBox(height: 14),
                  if (properties.isEmpty)
                    const _AdminState(
                      title: 'لا توجد عقارات',
                      message: 'ابدأ بإضافة أول عقار من زر الإضافة.',
                    ),
                  ...properties.map(
                    (p) => _AdminPropertyTile(
                      property: p,
                      onEdit: () => _edit(p),
                      onDelete: () => _remove(p),
                      onToggleSold: () => _toggleSold(p),
                      onTogglePublished: () => _togglePublished(p),
                      onNotifyPublisher: () => _notifyPublisher(p),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _notifyPublisher(Property property) async {
    final rawPhone = property.contactPhone?.trim() ?? '';
    if (rawPhone.isEmpty) {
      _showError('لا يوجد رقم واتساب محفوظ لهذا العقار.');
      return;
    }
    var phone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.startsWith('00')) phone = phone.substring(2);
    if (phone.startsWith('0')) phone = '963${phone.substring(1)}';
    if (!phone.startsWith('963') && phone.startsWith('9')) phone = '963$phone';
    final propertyUrl =
        'https://akaraqana.com/property/${Uri.encodeComponent(property.id)}';
    final message = [
      'مرحبًا، تمت الموافقة على نشر عقارك في «عقارك عنا».',
      '',
      'العقار: ${property.title}',
      'يمكنك مشاهدة الإعلان من الرابط التالي:',
      propertyUrl,
    ].join('\n');
    final whatsapp = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeQueryComponent(message)}',
    );
    if (!await launchUrl(whatsapp, mode: LaunchMode.externalApplication)) {
      _showError('تعذر فتح واتساب على الجهاز.');
    }
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.count,
    required this.views,
    required this.featured,
  });
  final int count;
  final int views;
  final int featured;
  @override
  Widget build(BuildContext context) => Card(
    color: adminTeal,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          const Icon(Icons.apartment, color: Colors.white, size: 34),
          const SizedBox(width: 14),
          Expanded(
            child: Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                _Stat(label: 'العقارات', value: count),
                _Stat(label: 'المشاهدات', value: views),
                _Stat(label: 'المميزة', value: featured),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.white70)),
      Text(
        '$value',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}

class _AdminPropertyTile extends StatelessWidget {
  const _AdminPropertyTile({
    required this.property,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleSold,
    required this.onTogglePublished,
    required this.onNotifyPublisher,
  });
  final Property property;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleSold;
  final VoidCallback onTogglePublished;
  final VoidCallback onNotifyPublisher;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  property.title,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: adminInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  formatPropertyPrice(property),
                  style: const TextStyle(
                    color: adminTeal,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  property.sold
                      ? 'مباع / مؤجر'
                      : (property.type == DealType.rent ? 'إيجار' : 'بيع'),
                  style: TextStyle(
                    color: property.sold ? Colors.red : const Color(0xff788783),
                    fontSize: 12,
                  ),
                ),
                if (!property.isPublished)
                  const Text(
                    'مخفي عن الزوار',
                    style: TextStyle(color: Colors.orange, fontSize: 12),
                  ),
                if (property.isDemo)
                  const Text(
                    'بيانات تجريبية',
                    style: TextStyle(
                      color: Colors.deepPurple,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 92,
            height: 82,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: property.images.isEmpty
                  ? const ColoredBox(
                      color: Color(0xffe3f2ee),
                      child: Icon(
                        Icons.home_work_outlined,
                        color: adminTeal,
                        size: 30,
                      ),
                    )
                  : AppNetworkImage(
                      url: property.images.first,
                      preferThumbnail: true,
                      fit: BoxFit.cover,
                      cacheWidth: 184,
                      placeholderColor: adminBackground,
                    ),
            ),
          ),
          IconButton(
            tooltip: 'حذف المنشور',
            onPressed: onDelete,
            color: Colors.red,
            icon: const Icon(Icons.delete_outline),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
              if (value == 'sold') onToggleSold();
              if (value == 'published') onTogglePublished();
              if (value == 'notify') onNotifyPublisher();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل')),
              PopupMenuItem(
                value: 'sold',
                child: Text(
                  property.sold ? 'إلغاء الحالة' : 'تحديد كمباع/مؤجر',
                ),
              ),
              PopupMenuItem(
                value: 'published',
                child: Text(
                  property.isPublished ? 'إخفاء عن الزوار' : 'إظهار للزوار',
                ),
              ),
              if (property.isPublished)
                const PopupMenuItem(
                  value: 'notify',
                  child: Text('إبلاغ المعلن عبر واتساب'),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete',
                child: Text('حذف', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _AdminState extends StatelessWidget {
  const _AdminState({required this.title, required this.message, this.action});
  final String title;
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const Icon(
            Icons.admin_panel_settings_outlined,
            color: adminTeal,
            size: 46,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: adminInk,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xff788783), height: 1.5),
          ),
          ?action,
        ],
      ),
    ),
  );
}
