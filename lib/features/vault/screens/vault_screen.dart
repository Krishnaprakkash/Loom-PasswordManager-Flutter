import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/decrypted_vault_item.dart';
import '../repositories/vault_items_repository.dart';
import '../repositories/local_vault_items_repository.dart';
import '../services/unlock_service.dart';
import '../services/vault_sync_service.dart';
import '../widgets/vault_item_card.dart';
import '../../../core/crypto/sodium_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import 'view_item_screen.dart';
import 'edit_item_screen.dart';
import 'add_item_screen.dart';

class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  List<DecryptedVaultItem> _items = [];
  List<DecryptedVaultItem> _filtered = [];
  bool _loading = true;
  bool _syncing = false;
  String? _error;
  UnlockResult? _unlock;
  String? _selectedTag;
  String _query = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unlock == null) {
      _unlock = ModalRoute.of(context)!.settings.arguments as UnlockResult?;
      if (_unlock == null) {
        setState(() {
          _error = 'No unlock result received';
          _loading = false;
        });
      } else {
        _load(_unlock!);
      }
    }
  }

  Future<void> _load(UnlockResult unlock) async {
    final localRepo = LocalVaultItemsRepository();
    final crypto = await ref.read(cryptoServiceProvider.future);
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    final sync = VaultSyncService(localRepo, remoteRepo);

    try {
      final cached = await sync.loadDecrypted(unlock.vaultId, unlock.vaultKey);
      setState(() {
        _items = cached;
        _loading = false;
      });
      _applyFilter();
    } catch (_) {}

    try {
      await sync.pushPending(unlock.vaultId);
      await sync.pullRemote(unlock.vaultId);
      final fresh = await sync.loadDecrypted(unlock.vaultId, unlock.vaultKey);
      if (mounted) {
        setState(() {
          _items = fresh;
          _loading = false;
        });
        _applyFilter();
      }
    } catch (e, st) {
      debugPrint('Sync error: $e\n$st');
      if (_items.isEmpty && mounted) {
        setState(() {
          _error = 'Failed to load vault items';
          _loading = false;
        });
      }
    }
  }

  Future<void> _sync() async {
    if (_unlock == null) return;
    setState(() => _syncing = true);
    final localRepo = LocalVaultItemsRepository();
    final crypto = await ref.read(cryptoServiceProvider.future);
    final remoteRepo = VaultItemsRepository(Supabase.instance.client, crypto);
    final sync = VaultSyncService(localRepo, remoteRepo);
    try {
      await sync.pushPending(_unlock!.vaultId);
      await sync.pullRemote(_unlock!.vaultId);
      final fresh =
          await sync.loadDecrypted(_unlock!.vaultId, _unlock!.vaultKey);
      if (mounted) {
        setState(() {
          _items = fresh;
        });
        _applyFilter();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sync failed — check connection')),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _deleteItem(DecryptedVaultItem item) async {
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
    if (_unlock != null) _load(_unlock!);
  }

  List<String> get _allTags =>
      _items.expand((i) => i.tags).toSet().toList()..sort();

  void _applyFilter() {
    setState(() {
      _filtered = _items.where((i) {
        final matchesQuery = _query.isEmpty || i.matches(_query);
        final matchesTag = _selectedTag == null || i.hasTag(_selectedTag!);
        return matchesQuery && matchesTag;
      }).toList();
    });
  }

  void _onSearch(String query) {
    _query = query;
    _applyFilter();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Loom', style: AppTheme.logoStyleSmall),
        actions: [
          Consumer(
            builder: (context, ref, _) {
              final mode = ref.watch(themeModeProvider);
              return IconButton(
                icon: Icon(
                  mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode,
                ),
                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
              );
            },
          ),
          IconButton(
            icon: _syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            onPressed: _syncing ? null : _sync,
          ),
          IconButton(
            icon: const Icon(Icons.person_add),
            onPressed: () {
              if (_unlock != null) {
                Navigator.of(context)
                    .pushNamed('/add-family-member', arguments: _unlock);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              if (_unlock != null) {
                Navigator.of(context)
                    .pushNamed('/settings', arguments: _unlock);
              }
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              decoration: const InputDecoration(
                                hintText: 'Search items',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: _onSearch,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .inputDecorationTheme
                                  .fillColor,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String?>(
                                value: _selectedTag,
                                hint: const Text('Tag'),
                                icon: const Icon(Icons.keyboard_arrow_down),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('All'),
                                  ),
                                  ..._allTags.map(
                                    (t) => DropdownMenuItem<String?>(
                                      value: t,
                                      child: Text(t),
                                    ),
                                  ),
                                ],
                                onChanged: (value) {
                                  _selectedTag = value;
                                  _applyFilter();
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _filtered.isEmpty
                          ? const Center(child: Text('No items'))
                          : ListView.builder(
                              itemCount: _filtered.length,
                              itemBuilder: (context, i) {
                                final item = _filtered[i];
                                return VaultItemCard(
                                  item: item,
                                  onTap: () async {
                                    final changed =
                                        await Navigator.of(context).pushNamed(
                                      '/view-item',
                                      arguments: ViewItemArgs(
                                        item: item,
                                        unlock: _unlock!,
                                        availableTags: _allTags,
                                        allItems: _items,
                                      ),
                                    );
                                    if (changed == true && _unlock != null) {
                                      _load(_unlock!);
                                    }
                                  },
                                  onEdit: () async {
                                    final saved =
                                        await Navigator.of(context).pushNamed(
                                      '/edit-item',
                                      arguments: EditItemArgs(
                                        item: item,
                                        unlock: _unlock!,
                                        availableTags: _allTags,
                                        allItems: _items,
                                      ),
                                    );
                                    if (saved == true && _unlock != null) {
                                      _load(_unlock!);
                                    }
                                  },
                                  onDelete: () => _deleteItem(item),
                                );
                              },
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final saved = await Navigator.of(context).pushNamed(
            '/add-item',
            arguments: AddItemArgs(
              unlock: _unlock!,
              availableTags: _allTags,
              allItems: _items,
            ),
          );
          if (saved == true && _unlock != null) _load(_unlock!);
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}