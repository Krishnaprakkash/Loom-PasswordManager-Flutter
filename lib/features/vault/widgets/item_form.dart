import 'package:material_ui/material_ui.dart';
import '../models/decrypted_vault_item.dart';
import '../../../core/widgets/button_spinner.dart';
import 'tag_picker_field.dart';

/// The fields shared by the new-item and edit-item screens.
///
/// No autofill hints: these are credentials for other services, and another
/// autofill provider shouldn't be offered a copy of them.
class ItemForm extends StatefulWidget {
  final TextEditingController titleController;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController notesController;
  final List<String> selectedTags;
  final List<String> availableTags;
  final List<DecryptedVaultItem> allItems;
  final ValueChanged<List<String>> onTagsChanged;
  final Future<void> Function(String tag, List<String> itemIds) onCreateTag;
  final String? error;
  final bool saving;
  final bool autofocus;
  final VoidCallback onSave;

  const ItemForm({
    super.key,
    required this.titleController,
    required this.usernameController,
    required this.passwordController,
    required this.notesController,
    required this.selectedTags,
    required this.availableTags,
    required this.allItems,
    required this.onTagsChanged,
    required this.onCreateTag,
    required this.error,
    required this.saving,
    required this.onSave,
    this.autofocus = false,
  });

  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  bool _revealPassword = false;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: widget.titleController,
          autofocus: widget.autofocus,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Title',
            hintText: 'e.g. Email',
          ),
        ),
        gap,
        TextField(
          controller: widget.usernameController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Username',
            hintText: 'e.g. name@example.com',
          ),
        ),
        gap,
        TextField(
          controller: widget.passwordController,
          obscureText: !_revealPassword,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Password',
            suffixIcon: IconButton(
              tooltip: _revealPassword ? 'Hide password' : 'Show password',
              icon: Icon(
                _revealPassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: () =>
                  setState(() => _revealPassword = !_revealPassword),
            ),
          ),
        ),
        gap,
        TextField(
          controller: widget.notesController,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Notes'),
          minLines: 3,
          maxLines: 6,
        ),
        gap,
        TagPickerField(
          selectedTags: widget.selectedTags,
          availableTags: widget.availableTags,
          allItems: widget.allItems,
          onSelectionChanged: widget.onTagsChanged,
          onCreateTag: widget.onCreateTag,
        ),
        gap,
        if (widget.error != null) ...[
          Text(
            widget.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        ElevatedButton(
          onPressed: widget.saving ? null : widget.onSave,
          child: widget.saving ? const ButtonSpinner() : const Text('Save'),
        ),
      ],
    );
  }
}
