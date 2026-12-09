import 'package:material_ui/material_ui.dart';

import '../services/outfit_service.dart';

/// "Emin misin?" sorar, onaylanırsa kombini siler. Silindiyse true döner.
Future<bool> confirmAndDeleteOutfit(
    BuildContext context, String outfitId) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Kombini sil'),
      content: const Text('Bu kombini silmek istediğine emin misin?'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await OutfitService().deleteOutfit(outfitId);
    messenger.showSnackBar(const SnackBar(content: Text('Kombin silindi')));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Silinemedi: $e')));
    return false;
  }
}
