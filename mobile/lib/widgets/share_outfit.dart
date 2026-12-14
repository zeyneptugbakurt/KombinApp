import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/outfit.dart';
import '../screens/upload/upload_screen.dart' show kCategories;
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// "Paylaş" alt penceresi: kombini bir arkadaşa mesajla gönder ya da
/// açıklama + parça linklerini panoya kopyala.
Future<void> showShareOutfitSheet(BuildContext context, Outfit outfit) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ShareSheet(outfit: outfit),
  );
}

class _ShareSheet extends StatefulWidget {
  final Outfit outfit;
  const _ShareSheet({required this.outfit});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _service = ChatService();
  late final Future<List<(String, String)>> _contacts = _service.contacts();
  final Set<String> _sent = {};

  Future<void> _sendTo(String uid, String name) async {
    try {
      await _service.send(
        otherUid: uid,
        otherName: name,
        outfitId: widget.outfit.id,
      );
      if (mounted) setState(() => _sent.add(uid));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gönderilemedi: $e')));
      }
    }
  }

  Future<void> _copy() async {
    final o = widget.outfit;
    final lines = <String>[
      '@${o.ownerName} kullanıcısının kombini (Kombin uygulaması)',
      if (o.description.isNotEmpty) o.description,
      if (o.tags.isNotEmpty) o.tags.map((t) => '#$t').join(' '),
      for (final it in o.items)
        '- ${kCategories[it.category] ?? it.category}: ${it.name}'
            '${it.storeName != null ? ' (${it.storeName})' : ''}'
            '${it.link != null ? ' ${it.link}' : ''}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kombin bilgisi panoya kopyalandı.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const SectionTitle('Kombini paylaş'),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _copy,
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Bilgileri ve linkleri kopyala'),
              ),
              const SizedBox(height: 16),
              const Text(
                'Arkadaşına gönder',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: FutureBuilder<List<(String, String)>>(
                  future: _contacts,
                  builder: (_, s) {
                    if (s.hasError) {
                      return Text('Kişiler yüklenemedi: ${s.error}');
                    }
                    if (!s.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final list = s.data!;
                    if (list.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Gönderebilmek için önce birini takip et.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      );
                    }
                    return ListView(
                      shrinkWrap: true,
                      children: [
                        for (final (uid, name) in list)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: UserAvatar(
                              uid: uid,
                              name: name,
                              radius: 18,
                            ),
                            title: Text('@$name'),
                            trailing: _sent.contains(uid)
                                ? const Pill(
                                    'Gönderildi',
                                    icon: Icons.check_rounded,
                                  )
                                : FilledButton(
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                    ),
                                    onPressed: () => _sendTo(uid, name),
                                    child: const Text('Gönder'),
                                  ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
