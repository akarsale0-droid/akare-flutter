import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'services.dart';

const editorTeal = Color(0xff087f75);
const editorInk = Color(0xff173b37);
const editorBackground = Color(0xfff6f9f8);

class PropertyEditorPage extends StatefulWidget {
  const PropertyEditorPage({this.property, super.key});
  final Property? property;
  @override
  State<PropertyEditorPage> createState() => _PropertyEditorPageState();
}

class _PropertyEditorPageState extends State<PropertyEditorPage> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController title,
      price,
      city,
      area,
      rooms,
      description,
      phone,
      oldPrice,
      latitude,
      longitude;
  final picker = ImagePicker();
  late List<String> existingImages;
  final selectedFiles = <XFile>[];
  late DealType type;
  late String propertyType;
  late String currency;
  late DateTime publishedAt;
  late bool sold;
  late bool featured;
  late bool published;
  bool saving = false;
  String? error;
  bool get editing => widget.property != null;

  @override
  void initState() {
    super.initState();
    final p = widget.property;
    title = TextEditingController(text: p?.title ?? '');
    price = TextEditingController(text: p == null ? '' : p.price.toString());
    city = TextEditingController(text: p?.city ?? '');
    area = TextEditingController(text: p?.area?.toString() ?? '');
    rooms = TextEditingController(text: p?.rooms?.toString() ?? '');
    description = TextEditingController(text: p?.description ?? '');
    phone = TextEditingController(text: p?.contactPhone ?? '');
    oldPrice = TextEditingController(text: p?.oldPrice?.toString() ?? '');
    latitude = TextEditingController(text: p?.latitude?.toString() ?? '');
    longitude = TextEditingController(text: p?.longitude?.toString() ?? '');
    existingImages = [...p?.images ?? const []];
    type = p?.type ?? DealType.sale;
    propertyType = p?.propertyType ?? 'apartment';
    currency = p?.currency ?? 'usd';
    publishedAt = p?.createdAt ?? DateTime.now();
    sold = p?.sold ?? false;
    featured = p?.isFeatured ?? false;
    published = p?.isPublished ?? true;
  }

  @override
  void dispose() {
    title.dispose();
    price.dispose();
    city.dispose();
    area.dispose();
    rooms.dispose();
    description.dispose();
    phone.dispose();
    oldPrice.dispose();
    latitude.dispose();
    longitude.dispose();
    super.dispose();
  }

  Future<void> chooseImages() async {
    final files = await picker.pickMultiImage(
      imageQuality: 75,
      maxWidth: 1600,
      maxHeight: 1200,
    );
    if (files.isNotEmpty) setState(() => selectedFiles.addAll(files));
  }

  Future<void> choosePublishedDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: publishedAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) {
      setState(() {
        publishedAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          publishedAt.hour,
          publishedAt.minute,
        );
      });
    }
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      var allImages = [...existingImages];
      final removed =
          widget.property?.images
              .where((url) => !existingImages.contains(url))
              .toList() ??
          const <String>[];
      final id = await saveProperty(
        id: widget.property?.id,
        title: title.text,
        price: num.parse(price.text),
        currency: currency,
        city: city.text,
        area: num.tryParse(area.text),
        rooms: int.tryParse(rooms.text),
        type: type,
        description: description.text,
        contactPhone: phone.text,
        images: allImages,
        sold: sold,
        propertyType: propertyType,
        latitude: double.tryParse(latitude.text),
        longitude: double.tryParse(longitude.text),
        isFeatured: featured,
        oldPrice: num.tryParse(oldPrice.text),
        isPublished: published,
        publishedAt: publishedAt,
      );
      if (selectedFiles.isNotEmpty) {
        final uploaded = await uploadPropertyImages(selectedFiles);
        allImages = [...allImages, ...uploaded];
        await saveProperty(
          id: id,
          title: title.text,
          price: num.parse(price.text),
          currency: currency,
          city: city.text,
          area: num.tryParse(area.text),
          rooms: int.tryParse(rooms.text),
          type: type,
          description: description.text,
          contactPhone: phone.text,
          images: allImages,
          sold: sold,
          propertyType: propertyType,
          latitude: double.tryParse(latitude.text),
          longitude: double.tryParse(longitude.text),
          isFeatured: featured,
          oldPrice: num.tryParse(oldPrice.text),
          isPublished: published,
          publishedAt: publishedAt,
        );
      }
      if (removed.isNotEmpty) await deletePropertyImages(removed);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  InputDecoration inputDecoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Theme.of(context).colorScheme.surface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    appBar: AppBar(
      backgroundColor: Theme.of(context).colorScheme.surface,
      elevation: 0,
      title: Text(
        editing ? 'تعديل العقار' : 'إضافة عقار',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
            children: [
              TextFormField(
                controller: title,
                decoration: inputDecoration('عنوان العقار'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'العنوان مطلوب' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: inputDecoration('السعر'),
                      validator: (v) => num.tryParse(v ?? '') == null
                          ? 'أدخل سعراً صحيحاً'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<DealType>(
                      initialValue: type,
                      decoration: inputDecoration('نوع العرض'),
                      items: const [
                        DropdownMenuItem(
                          value: DealType.sale,
                          child: Text('بيع'),
                        ),
                        DropdownMenuItem(
                          value: DealType.rent,
                          child: Text('إيجار'),
                        ),
                      ],
                      onChanged: (v) =>
                          setState(() => type = v ?? DealType.sale),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: currency,
                decoration: inputDecoration('عملة السعر'),
                items: const [
                  DropdownMenuItem(
                    value: 'usd',
                    child: Text('دولار أمريكي (USD)'),
                  ),
                  DropdownMenuItem(
                    value: 'syp',
                    child: Text('ليرة سورية (ل.س)'),
                  ),
                ],
                onChanged: (v) => setState(() => currency = v ?? 'usd'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: propertyType,
                decoration: inputDecoration('نوع العقار'),
                items: const [
                  DropdownMenuItem(value: 'apartment', child: Text('شقة')),
                  DropdownMenuItem(value: 'villa', child: Text('فيلا')),
                  DropdownMenuItem(value: 'farm', child: Text('مزرعة')),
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
                onChanged: (v) =>
                    setState(() => propertyType = v ?? 'apartment'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: city,
                      decoration: inputDecoration('المدينة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: area,
                      keyboardType: TextInputType.number,
                      decoration: inputDecoration('المساحة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: rooms,
                      keyboardType: TextInputType.number,
                      decoration: inputDecoration('الغرف'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: inputDecoration('رقم التواصل'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: oldPrice,
                keyboardType: TextInputType.number,
                decoration: inputDecoration('السعر السابق (اختياري للتخفيض)'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: saving ? null : choosePublishedDate,
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(
                  'تاريخ النشر: ${publishedAt.year.toString().padLeft(4, '0')}-${publishedAt.month.toString().padLeft(2, '0')}-${publishedAt.day.toString().padLeft(2, '0')}',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: latitude,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: inputDecoration('خط العرض'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: longitude,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: inputDecoration('خط الطول'),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                value: featured,
                onChanged: (v) => setState(() => featured = v),
                title: const Text('عقار مميز يظهر في الأعلى'),
                activeThumbColor: editorTeal,
                contentPadding: EdgeInsets.zero,
              ),
              TextFormField(
                controller: description,
                minLines: 4,
                maxLines: 7,
                decoration: inputDecoration('الوصف'),
              ),
              SwitchListTile(
                value: sold,
                onChanged: (v) => setState(() => sold = v),
                title: const Text('العقار مباع / مؤجر'),
                activeThumbColor: editorTeal,
                contentPadding: EdgeInsets.zero,
              ),
              SwitchListTile(
                value: published,
                onChanged: (v) => setState(() => published = v),
                title: const Text('المنشور ظاهر للزوار'),
                subtitle: const Text('أوقفه مؤقتًا بدل حذفه نهائيًا'),
                activeThumbColor: editorTeal,
                contentPadding: EdgeInsets.zero,
              ),
              _ImagesSection(
                existingImages: existingImages,
                selectedFiles: selectedFiles,
                onAdd: chooseImages,
                onRemoveExisting: (url) =>
                    setState(() => existingImages.remove(url)),
                onRemoveNew: (file) =>
                    setState(() => selectedFiles.remove(file)),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: saving ? null : save,
                style: FilledButton.styleFrom(
                  backgroundColor: editorTeal,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(saving ? 'جارٍ الحفظ...' : 'حفظ العقار'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ImagesSection extends StatelessWidget {
  const _ImagesSection({
    required this.existingImages,
    required this.selectedFiles,
    required this.onAdd,
    required this.onRemoveExisting,
    required this.onRemoveNew,
  });
  final List<String> existingImages;
  final List<XFile> selectedFiles;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemoveExisting;
  final ValueChanged<XFile> onRemoveNew;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'صور العقار',
            style: TextStyle(
              color: editorInk,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(
              Icons.add_photo_alternate_outlined,
              color: editorTeal,
            ),
            label: const Text('اختيار صور'),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (existingImages.isEmpty && selectedFiles.isEmpty)
        const Text(
          'لم تتم إضافة صور بعد.',
          style: TextStyle(color: Color(0xff71847f)),
        ),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          ...existingImages.map(
            (url) => _ImageThumb(
              image: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined, color: editorTeal),
              ),
              onRemove: () => onRemoveExisting(url),
            ),
          ),
          ...selectedFiles.map(
            (file) => _ImageThumb(
              image: FutureBuilder(
                future: file.readAsBytes(),
                builder: (_, snapshot) => snapshot.hasData
                    ? Image.memory(snapshot.data!, fit: BoxFit.cover)
                    : const Center(
                        child: CircularProgressIndicator(color: editorTeal),
                      ),
              ),
              onRemove: () => onRemoveNew(file),
            ),
          ),
        ],
      ),
    ],
  );
}

class _ImageThumb extends StatelessWidget {
  const _ImageThumb({required this.image, required this.onRemove});
  final Widget image;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 110,
          height: 90,
          child: ColoredBox(color: const Color(0xffdcefea), child: image),
        ),
      ),
      Positioned(
        top: 3,
        right: 3,
        child: InkWell(
          onTap: onRemove,
          child: const CircleAvatar(
            radius: 12,
            backgroundColor: Colors.white,
            child: Icon(Icons.close, size: 15, color: Colors.red),
          ),
        ),
      ),
    ],
  );
}
