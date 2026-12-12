import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:password_vault/features/vault/widgets/tag_filter_pill.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/decrypted_vault_item.dart';
import '../repositories/vault_items_repository.dart';
import '../repositories/local_vault_items_repository.dart';
import '../services/unlock_service.dart';
import '../services/vault_sync_service.dart';
import '../widgets/vault_item_card.dart';
import '../../../core/crypto/sodium_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/button_spinner.dart';
import '../../../core/widgets/theme_toggle_button.dart';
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
  List<String> _selectedTags = [];
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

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
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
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
      final matchesTags = _selectedTags.isEmpty ||
          _selectedTags.every((tag) => i.hasTag(tag));
      return matchesQuery && matchesTags;
    }).toList();
  });
}

  void _onSearch(String query) {
    _query = query;
    _applyFilter();
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load(_unlock!);
  }

  void _clearFilters() {
    _searchCtrl.clear();
    _query = '';
    _selectedTags = [];
    _applyFilter();
  }

  Future<void> _addItem() async {
    final saved = await Navigator.of(context).pushNamed(
      '/add-item',
      arguments: AddItemArgs(
        unlock: _unlock!,
        availableTags: _allTags,
        allItems: _items,
      ),
    );
    if (saved == true) _load(_unlock!);
  }

  Future<void> _editItem(DecryptedVaultItem item) async {
    final saved = await Navigator.of(context).pushNamed(
      '/edit-item',
      arguments: EditItemArgs(
        item: item,
        unlock: _unlock!,
        availableTags: _allTags,
        allItems: _items,
      ),
    );
    if (saved == true) _load(_unlock!);
  }

  Widget _buildList() {
    if (_filtered.isNotEmpty) {
      return ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        // Room for the add button, so it never covers the last card.
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: _filtered.length,
        itemBuilder: (context, i) {
          final item = _filtered[i];
          return VaultItemCard(
            // Keeps expanded and revealed state with its own item.
            key: ValueKey(item.id),
            item: item,
            onEdit: () => _editItem(item),
            onDelete: () => _deleteItem(item),
          );
        },
      );
    }
    // Still a scrollable, so pull-to-refresh works on an empty vault.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          _items.isEmpty
              ? 'No items yet. Tap + to add your first login.'
              : 'No matches.',
          textAlign: TextAlign.center,
        ),
        if (_items.isNotEmpty)
          Center(
            child: TextButton(
              onPressed: _clearFilters,
              child: const Text('Clear filters'),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Loom', style: AppTheme.logoStyleSmall(context)),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: 'Sync',
            icon: _syncing ? const ButtonSpinner() : const Icon(Icons.sync),
            onPressed: _syncing || _unlock == null ? null : _sync,
          ),
          IconButton(
            tooltip: 'Settings',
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
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      if (_unlock != null)
                        TextButton(
                          onPressed: _retry,
                          child: const Text('Retry'),
                        ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Search items',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged: _onSearch,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TagFilterPill(
                            selectedTags: _selectedTags,
                            availableTags: _allTags,
                            onChanged: (tags) {
                              setState(() => _selectedTags = tags);
                              _applyFilter();
                            },
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _sync,
                        child: _buildList(),
                      ),
                    ),
                  ],
                ),
      floatingActionButton: _unlock == null
          ? null
          : FloatingActionButton(
              tooltip: 'Add item',
              onPressed: _addItem,
              child: const Icon(Icons.add),
            ),
    );
  }
}
