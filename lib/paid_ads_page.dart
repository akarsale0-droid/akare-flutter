import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'models.dart';
import 'services.dart';

const _teal = Color(0xff087f70);
const _ink = Color(0xff173f38);

class PaidAdsPage extends StatefulWidget {
  const PaidAdsPage({super.key});

  @override
  State<PaidAdsPage> createState() => _PaidAdsPageState();
}

class _PaidAdsPageState extends State<PaidAdsPage> {
  List<PaidAd> ads = const [];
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
      ads = await fetchAdminPaidAds();
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _edit([PaidAd? ad]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _PaidAdDialog(ad: ad),
    );
    if (changed == true) _load();
  }

  Future<void> _delete(PaidAd ad) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف الإعلان'),
        content: Text('هل تريد حذف «${ad.title}»؟'),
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
      await deletePaidAd(ad.id);
      _load();
    } catch (e) {
      _showError(e.toString());
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffe3f2ee),
    appBar: AppBar(
      title: const Text(
        'الإعلانات المدفوعة',
        style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
      ),
      backgroundColor: const Color(0xffe3f2ee),
      elevation: 0,
      actions: [
        IconButton(
          onPressed: _load,
          icon: const Icon(Icons.refresh, color: _teal),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _edit(),
      backgroundColor: _teal,
      icon: const Icon(Icons.add, color: Colors.white),
      label: const Text('إضافة إعلان', style: TextStyle(color: Colors.white)),
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator(color: _teal))
        : error != null
        ? Center(child: Text(error!))
        : RefreshIndicator(
            onRefresh: _load,
            child: ads.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 180),
                      Center(child: Text('لا توجد إعلانات بعد.')),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                    itemCount: ads.length,
                    itemBuilder: (_, index) => _AdTile(
                      ad: ads[index],
                      onEdit: () => _edit(ads[index]),
                      onDelete: () => _delete(ads[index]),
                    ),
                  ),
          ),
  );
}

class _AdTile extends StatelessWidget {
  const _AdTile({
    required this.ad,
    required this.onEdit,
    required this.onDelete,
  });
  final PaidAd ad;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    elevation: 0,
    child: ListTile(
      contentPadding: const EdgeInsets.all(10),
      leading: SizedBox(
        width: 68,
        height: 68,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ad.imageUrl == null || ad.imageUrl!.isEmpty
              ? const ColoredBox(
                  color: Color(0xffe3f2ee),
                  child: Icon(Icons.campaign_outlined, color: _teal),
                )
              : Image.network(
                  ad.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined, color: _teal),
                ),
        ),
      ),
      title: Text(
        ad.title,
        textAlign: TextAlign.right,
        style: const TextStyle(fontWeight: FontWeight.bold, color: _ink),
      ),
      subtitle: Text(
        '${platformLabel(ad.platform)}  •  ${ad.clicksCount} نقرة\n${ad.isActive ? 'نشط' : 'متوقف'}',
        textAlign: TextAlign.right,
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'edit') onEdit();
          if (value == 'delete') onDelete();
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('تعديل')),
          PopupMenuItem(value: 'delete', child: Text('حذف')),
        ],
      ),
    ),
  );
}

class _PaidAdDialog extends StatefulWidget {
  const _PaidAdDialog({this.ad});
  final PaidAd? ad;
  @override
  State<_PaidAdDialog> createState() => _PaidAdDialogState();
}

class _PaidAdDialogState extends State<_PaidAdDialog> {
  late final TextEditingController title;
  late final TextEditingController description;
  late final TextEditingController targetUrl;
  late final TextEditingController order;
  late final TextEditingController startsAt;
  late final TextEditingController endsAt;
  late String platform;
  late bool active;
  XFile? selectedImage;
  String? savedImageUrl;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final ad = widget.ad;
    title = TextEditingController(text: ad?.title ?? '');
    description = TextEditingController(text: ad?.description ?? '');
    savedImageUrl = ad?.imageUrl;
    targetUrl = TextEditingController(text: ad?.targetUrl ?? '');
    order = TextEditingController(text: '${ad?.sortOrder ?? 0}');
    startsAt = TextEditingController(text: _dateText(ad?.startsAt));
    endsAt = TextEditingController(text: _dateText(ad?.endsAt));
    platform = ad?.platform ?? 'whatsapp';
    active = ad?.isActive ?? true;
  }

  String _dateText(DateTime? date) => date == null
      ? ''
      : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  DateTime? _parseDate(String value) => DateTime.tryParse(value.trim());

  Future<void> _pickImage() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1600,
    );
    if (image != null && mounted) setState(() => selectedImage = image);
  }

  @override
  void dispose() {
    for (final controller in [
      title,
      description,
      targetUrl,
      order,
      startsAt,
      endsAt,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (title.text.trim().length < 2 || targetUrl.text.trim().isEmpty) return;
    setState(() => saving = true);
    try {
      var imageUrl = savedImageUrl;
      if (selectedImage != null) {
        imageUrl = await uploadPaidAdImage(selectedImage!);
      }
      await savePaidAd(
        id: widget.ad?.id,
        title: title.text,
        description: description.text,
        imageUrl: imageUrl,
        targetUrl: targetUrl.text,
        platform: platform,
        sortOrder: int.tryParse(order.text.trim()) ?? 0,
        isActive: active,
        startsAt: _parseDate(startsAt.text),
        endsAt: _parseDate(endsAt.text)
            ?.add(const Duration(hours: 23, minutes: 59, seconds: 59)),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.ad == null ? 'إضافة إعلان مدفوع' : 'تعديل الإعلان'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              style: const TextStyle(fontWeight: FontWeight.normal),
              decoration: const InputDecoration(
                labelText: 'عنوان الإعلان *',
                labelStyle: TextStyle(fontWeight: FontWeight.normal),
                floatingLabelStyle: TextStyle(fontWeight: FontWeight.normal),
              ),
            ),
            TextField(
              controller: description,
              style: const TextStyle(fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'وصف مختصر',
                labelStyle: TextStyle(fontWeight: FontWeight.bold),
                floatingLabelStyle: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: saving ? null : _pickImage,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  selectedImage == null
                      ? 'اختيار صورة من الجهاز'
                      : 'تم اختيار صورة جديدة',
                ),
              ),
            ),
            if ((savedImageUrl ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: SizedBox(
                  height: 72,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      savedImageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.image_outlined),
                    ),
                  ),
                ),
              ),
            TextField(
              controller: targetUrl,
              decoration: const InputDecoration(
                labelText: 'رابط التحويل *',
                hintText: 'https:// أو whatsapp:// أو tel:',
              ),
              keyboardType: TextInputType.url,
            ),
            DropdownButtonFormField<String>(
              initialValue: platform,
              decoration: const InputDecoration(labelText: 'المنصة'),
              items: const [
                DropdownMenuItem(value: 'whatsapp', child: Text('واتساب')),
                DropdownMenuItem(value: 'facebook', child: Text('Facebook')),
                DropdownMenuItem(value: 'instagram', child: Text('Instagram')),
                DropdownMenuItem(value: 'telegram', child: Text('Telegram')),
                DropdownMenuItem(
                  value: 'website',
                  child: Text('موقع إلكتروني'),
                ),
                DropdownMenuItem(value: 'other', child: Text('أخرى')),
              ],
              onChanged: (value) => setState(() => platform = value ?? 'other'),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'ترتيب الظهور',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('نشط'),
                    value: active,
                    onChanged: (value) => setState(() => active = value),
                  ),
                ),
              ],
            ),
            TextField(
              controller: startsAt,
              decoration: const InputDecoration(
                labelText: 'بداية الإعلان (YYYY-MM-DD)',
              ),
            ),
            TextField(
              controller: endsAt,
              decoration: const InputDecoration(
                labelText: 'نهاية الإعلان (YYYY-MM-DD)',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: saving ? null : _save,
        child: saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('حفظ'),
      ),
    ],
  );
}

String platformLabel(String value) => switch (value) {
  'whatsapp' => 'واتساب',
  'facebook' => 'Facebook',
  'instagram' => 'Instagram',
  'telegram' => 'Telegram',
  'website' => 'موقع إلكتروني',
  _ => 'منصة أخرى',
};
