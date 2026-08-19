import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/decrypted_vault_item.dart';
import '../services/unlock_service.dart';
import 'edit_item_screen.dart';
import '../repositories/local_vault_items_repository.dart';

class ViewItemArgs {
  final DecryptedVaultItem item;
  final UnlockResult unlock;
  final List<String> availableTags;
  final List<DecryptedVaultItem> allItems;
  ViewItemArgs({
    required this.item,
    required this.unlock,
    required this.availableTags,
    required this.allItems,
  });
}

class ViewItemScreen extends StatefulWidget {
  const ViewItemScreen({super.key});

  @override
  State<ViewItemScreen> createState() => _ViewItemScreenState();
}

class _ViewItemScreenState extends State<ViewItemScreen> {
  bool _revealPassword = false;

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as ViewItemArgs;
    final item = args.item;

    return Scaffold(
      appBar: AppBar(title: Text(item.title)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _Field(label: 'Title', value: item.title),
            _Field(label: 'Username', value: item.username),
            _Field(
              label: 'Password',
              value: _revealPassword ? item.password : '••••••••',
              trailing: IconButton(
                icon: Icon(
                  _revealPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () =>
                    setState(() => _revealPassword = !_revealPassword),
              ),
            ),
            _Field(label: 'Notes', value: item.notes),
            _Field(label: 'Tags', value: item.tags.isEmpty ? '—' : item.tags.join(', ')),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      final saved = await Navigator.of(context).pushNamed(
                        '/edit-item',
                        arguments: EditItemArgs(
                          item: item,
                          unlock: args.unlock,
                          availableTags: args.availableTags,
                          allItems: args.allItems,
                        ),
                      );
                      if (saved == true && context.mounted) {
                        Navigator.of(context).pop(true);
                      }
                    },
                    child: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete item?'),
                          content: Text('This will permanently delete "${item.title}".'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text('Delete', style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                      final localRepo = LocalVaultItemsRepository();
                      await localRepo.markPendingDelete(item.id);
                      try {
                        await Supabase.instance.client
                            .from('vault_items')
                            .delete()
                            .eq('id', item.id);
                        await localRepo.hardDelete(item.id);
                      } catch (_) {
                        // stays queued, retried next sync
                      }
                      if (context.mounted) Navigator.of(context).pop(true);
                    },
                    child: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final String value;
  final Widget? trailing;

  const _Field({required this.label, required this.value, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey)),
                Text(value, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}