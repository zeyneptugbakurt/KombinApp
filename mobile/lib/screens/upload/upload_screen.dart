import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/outfit.dart';
import '../../services/ai_service.dart';
import '../../services/outfit_service.dart';
import '../../theme/app_theme.dart';

const kCategories = {
  'ust': 'Üst',
  'alt': 'Alt',
  'elbise': 'Elbise',
  'dis_giyim': 'Dış giyim',
  'ayakkabi': 'Ayakkabı',
  'canta': 'Çanta',
  'aksesuar': 'Aksesuar',
};

class UploadScreen extends StatefulWidget {
  final VoidCallback? onUploaded;
  const UploadScreen({super.key, this.onUploaded});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  Uint8List? _image;
  final _desc = TextEditingController();
  final _tags = TextEditingController();
  final List<OutfitItem> _items = [];
  bool _askAi = true;
  bool _saving = false;
  bool _picking = false;

  Future<void> _pick(ImageSource source) async {
    if (_picking) return;
    // pickImage, tıklamanın hemen içinde (başka await'ten önce) çağrılmalı;
    // yoksa tarayıcı dosya penceresini açmayabilir.
    final future = ImagePicker().pickImage(
        // Firestore'a sığsın diye küçült + sıkıştır (~100-300 KB)
        source: source, maxWidth: 900, maxHeight: 1200, imageQuality: 70);
    setState(() => _picking = true);
    try {
      final x = await future;
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (mounted) setState(() => _image = bytes);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _addItemDialog() async {
    String category = 'ust';
    final name = TextEditingController();
    final store = TextEditingController();
    final link = TextEditingController();

    final item = await showDialog<OutfitItem>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Parça ekle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                items: kCategories.entries
                    .map((e) =>
                        DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setLocal(() => category = v!),
                decoration: const InputDecoration(labelText: 'Kategori'),
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: name,
                  decoration: const InputDecoration(
                      labelText: 'Parça (ör. Beyaz keten gömlek)')),
              const SizedBox(height: 8),
              TextField(
                  controller: store,
                  decoration:
                      const InputDecoration(labelText: 'Mağaza (isteğe bağlı)')),
              const SizedBox(height: 8),
              TextField(
                  controller: link,
                  keyboardType: TextInputType.url,
                  decoration:
                      const InputDecoration(labelText: 'Link (isteğe bağlı)')),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                Navigator.pop(
                  ctx,
                  OutfitItem(
                    category: category,
                    name: name.text.trim(),
                    storeName:
                        store.text.trim().isEmpty ? null : store.text.trim(),
                    link: link.text.trim().isEmpty ? null : link.text.trim(),
                  ),
                );
              },
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
    if (item != null) setState(() => _items.add(item));
  }

  Future<void> _save() async {
    if (_image == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Önce fotoğraf seç.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final id = await OutfitService().createOutfit(
        imageBytes: _image!,
        description: _desc.text.trim(),
        tags: _tags.text
            .split(',')
            .map((t) => t.trim().toLowerCase())
            .where((t) => t.isNotEmpty)
            .toList(),
        items: _items,
      );
      if (_askAi) {
        // Beklemeden tetikle; sonuç Firestore üzerinden ekrana düşer.
        AiService().requestAnalysis(id).catchError((e) {
          debugPrint('AI hatası: $e');
        });
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kombin paylaşıldı!')));
      setState(() {
        _image = null;
        _items.clear();
        _desc.clear();
        _tags.clear();
      });
      widget.onUploaded?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Yükleme hatası: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kombin yükle')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Önizleme: en fazla 300 px yükseklik, ortalanmış, tamamı görünür.
          Center(
            child: Container(
              height: 300,
              width: 225,
              decoration: AppDeco.card(r: 26, color: AppColors.butterSoft),
              clipBehavior: Clip.antiAlias,
              child: _image == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.add_photo_alternate_outlined,
                              size: 34, color: AppColors.blushDark),
                        ),
                        SizedBox(height: 10),
                        Text('Kombin fotoğrafı',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink)),
                        Text('Galeriden seç',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.muted)),
                      ],
                    )
                  : Image.memory(_image!, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Wrap(spacing: 8, children: [
              FilledButton.icon(
                onPressed:
                    _picking ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(_image == null ? 'Fotoğraf seç' : 'Değiştir'),
              ),
              if (!kIsWeb)
                OutlinedButton.icon(
                  onPressed:
                      _picking ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Kamerayla çek'),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Açıklama')),
          const SizedBox(height: 12),
          TextField(
              controller: _tags,
              decoration: const InputDecoration(
                  labelText: 'Etiketler (virgülle: okul, yaz, casual)')),
          const SizedBox(height: 20),
          SectionTitle(
            'Parçalar',
            trailing: TextButton.icon(
                onPressed: _addItemDialog,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Parça ekle')),
          ),
          const Text(
            'Mağaza ve link girmek zorunlu değil. Boş bırakırsan yapay zekâ '
            'benzer ürünleri bulmaya çalışır.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ..._items.asMap().entries.map((e) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: AppDeco.card(r: 18),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.blushSoft,
                    child: Icon(Icons.checkroom_outlined,
                        color: AppColors.blushDark, size: 20),
                  ),
                  title: Text(e.value.name),
                  subtitle: Text([
                    kCategories[e.value.category] ?? e.value.category,
                    if (e.value.storeName != null) e.value.storeName!,
                  ].join(' · ')),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _items.removeAt(e.key)),
                  ),
                ),
              )),
          const SizedBox(height: 8),
          Container(
            decoration: AppDeco.card(r: 20),
            child: SwitchListTile(
              value: _askAi,
              onChanged: (v) => setState(() => _askAi = v),
              secondary: const CircleAvatar(
                backgroundColor: AppColors.butterSoft,
                child: Icon(Icons.auto_awesome, color: AppColors.blushDark),
              ),
              title: const Text('AI ile analiz et',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Renk uyumu, trend puanı ve mağaza önerisi'),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Paylaş'),
          ),
        ],
      ),
    );
  }
}
