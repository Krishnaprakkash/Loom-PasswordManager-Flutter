import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/add_family_member_service.dart';
import '../services/unlock_service.dart';
import '../../../core/crypto/sodium_provider.dart';

class AddFamilyMemberScreen extends ConsumerStatefulWidget {
  const AddFamilyMemberScreen({super.key});

  @override
  ConsumerState<AddFamilyMemberScreen> createState() =>
      _AddFamilyMemberScreenState();
}

class _AddFamilyMemberScreenState
    extends ConsumerState<AddFamilyMemberScreen> {
  final _emailCtrl = TextEditingController();
  bool _saving = false;
  String? _error;
  List<String> _members = [];
  bool _loadingMembers = true;
  UnlockResult? _unlock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unlock == null) {
      _unlock = ModalRoute.of(context)!.settings.arguments as UnlockResult;
      _loadMembers(_unlock!);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMembers(UnlockResult unlock) async {
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final service = AddFamilyMemberService(crypto);
      final emails = await service.fetchMemberEmails(unlock.vaultId);
      if (mounted) {
        setState(() {
          _members = emails;
          _loadingMembers = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMembers = false);
    }
  }

  Future<void> _add(UnlockResult unlock) async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Email is required');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final crypto = await ref.read(cryptoServiceProvider.future);
      final service = AddFamilyMemberService(crypto);
      await service.addMemberByEmail(
        email: email,
        vaultId: unlock.vaultId,
        vaultKey: unlock.vaultKey,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlock =
        ModalRoute.of(context)!.settings.arguments as UnlockResult;
    return Scaffold(
      appBar: AppBar(title: const Text('Add Family Member')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 20, bottom: 5),
              child: Text('Their account email', style: TextStyle(fontSize: 13, color: Colors.grey))
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _emailCtrl,
              decoration: const InputDecoration(
                hintText: 'name@example.com',
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 20),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
            ],
            Center(
              child: ElevatedButton(
                onPressed: _saving ? null : () => _add(unlock),
                child: _saving
                    ? const CircularProgressIndicator()
                    : const Text('Add to Vault'),
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Current members',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            _loadingMembers
                ? const CircularProgressIndicator()
                : Expanded(
                    child: ListView.builder(
                      itemCount: _members.length,
                      itemBuilder: (context, i) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person),
                        title: Text(_members[i]),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}