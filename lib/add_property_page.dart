import 'package:material_ui/material_ui.dart';

import 'services.dart';

class AddPropertyPage extends StatefulWidget {
  const AddPropertyPage({super.key});

  @override
  State<AddPropertyPage> createState() => _AddPropertyPageState();
}

class _AddPropertyPageState extends State<AddPropertyPage> {
  final formKey = GlobalKey<FormState>();
  final titleController = TextEditingController();
  final priceController = TextEditingController();
  final priceLabelController = TextEditingController();
  final cityController = TextEditingController();
  final areaController = TextEditingController();
  final roomsController = TextEditingController();
  final descriptionController = TextEditingController();
  final phoneController = TextEditingController();
  String deal = 'sale';
  String propertyType = 'apartment';
  bool submitting = false;

  @override
  void dispose() {
    titleController.dispose();
    priceController.dispose();
    priceLabelController.dispose();
    cityController.dispose();
    areaController.dispose();
    roomsController.dispose();
    descriptionController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!formKey.currentState!.validate()) return;
    final label = priceLabelController.text.trim();
    final price = num.tryParse(priceController.text.trim()) ?? 0;
    if (label.isEmpty && price <= 0) {
      _showError('أدخل السعر أو اكتب «السعر عند التواصل».');
      return;
    }
    setState(() => submitting = true);
    try {
      await submitPropertyRequest(
        title: titleController.text,
        price: price,
        priceLabel: label.isEmpty ? null : label,
        city: cityController.text,
        area: num.tryParse(areaController.text.trim()),
        rooms: int.tryParse(roomsController.text.trim()),
        type: deal,
        propertyType: propertyType,
        description: descriptionController.text,
        contactPhone: phoneController.text,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('تم إرسال العقار للمراجعة'),
          content: const Text(
            'سيظهر عقارك للزوار بعد مراجعته والموافقة عليه من المدير.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('حسنًا'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      final message = error.toString().replaceFirst('Exception: ', '');
      _showError(message);
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('إضافة عقار'),
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      elevation: 0,
    ),
    body: Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'أرسل عقارك للمراجعة',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'لن يظهر الإعلان للزوار إلا بعد موافقة المدير.',
                    style: TextStyle(color: Color(0xff66736f)),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: titleController,
                    decoration: _decoration('عنوان العقار'),
                    validator: (value) => value == null || value.trim().length < 3
                        ? 'أدخل عنوانًا من 3 أحرف على الأقل'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: deal,
                          decoration: _decoration('نوع العرض'),
                          items: const [
                            DropdownMenuItem(value: 'sale', child: Text('بيع')),
                            DropdownMenuItem(value: 'rent', child: Text('إيجار')),
                          ],
                          onChanged: submitting ? null : (value) => setState(() => deal = value ?? 'sale'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: propertyType,
                          decoration: _decoration('نوع العقار'),
                          items: const [
                            DropdownMenuItem(value: 'apartment', child: Text('شقة')),
                            DropdownMenuItem(value: 'house', child: Text('منزل')),
                            DropdownMenuItem(value: 'villa_farm', child: Text('فيلا / مزرعة')),
                            DropdownMenuItem(value: 'land', child: Text('أرض')),
                            DropdownMenuItem(value: 'shop', child: Text('محل')),
                            DropdownMenuItem(value: 'office', child: Text('مكتب')),
                          ],
                          onChanged: submitting ? null : (value) => setState(() => propertyType = value ?? 'apartment'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceController,
                    keyboardType: TextInputType.number,
                    decoration: _decoration('السعر بالليرة السورية', hint: 'مثال: 850000000'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceLabelController,
                    decoration: _decoration('أو عبارة السعر', hint: 'السعر عند التواصل'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(controller: cityController, decoration: _decoration('المدينة / المنطقة')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextFormField(controller: areaController, keyboardType: TextInputType.number, decoration: _decoration('المساحة م²'))),
                      const SizedBox(width: 10),
                      Expanded(child: TextFormField(controller: roomsController, keyboardType: TextInputType.number, decoration: _decoration('عدد الغرف'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descriptionController,
                    maxLines: 4,
                    decoration: _decoration('وصف العقار'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: _decoration('رقم التواصل / واتساب'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'أدخل رقم التواصل'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: submitting ? null : _submit,
                    icon: submitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_outlined),
                    label: Text(submitting ? 'جارٍ الإرسال...' : 'إرسال للمراجعة'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
