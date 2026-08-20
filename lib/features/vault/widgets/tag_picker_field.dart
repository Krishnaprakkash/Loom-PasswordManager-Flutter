import 'package:flutter/material.dart';
import '../models/decrypted_vault_item.dart';
import '../utils/tag_utils.dart';

class TagPickerField extends StatefulWidget {
  final List<String> selectedTags;
  final List<String> availableTags;
  final List<DecryptedVaultItem> allItems;
  final ValueChanged<List<String>> onSelectionChanged;
  final Future<void> Function(String newTag, List<String> itemIds) onCreateTag;

  const TagPickerField({
    super.key,
    required this.selectedTags,
    required this.availableTags,
    required this.allItems,
    required this.onSelectionChanged,
    required this.onCreateTag,
  });

  @override
  State<TagPickerField> createState() => _TagPickerFieldState();
}

class _TagPickerFieldState extends State<TagPickerField> {
  late List<String> _tags;

  @override
  void initState() {
    super.initState();
    _tags = List.of(widget.selectedTags);
  }

  Future<void> _openPicker() async {
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _TagPickerSheet(
        initiallySelected: _tags,
        availableTags: widget.availableTags,
        allItems: widget.allItems,
        onCreateTag: widget.onCreateTag,
      ),
    );
    if (result != null) {
      setState(() => _tags = result);
      widget.onSelectionChanged(_tags);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 20, bottom: 5),
          child: Text('Tags', style: TextStyle(fontSize: 12, color: Colors.grey)),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: _openPicker,
          child: InputDecorator(
            decoration: const InputDecoration(border: OutlineInputBorder()),
            child: _tags.isEmpty
                ? const Text('Tap to select tags')
                : Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _tags.map((t) => Chip(label: Text(t))).toList(),
                  ),
          ),
        ),
      ],
    );
  }
}

class _TagPickerSheet extends StatefulWidget {
  final List<String> initiallySelected;
  final List<String> availableTags;
  final List<DecryptedVaultItem> allItems;
  final Future<void> Function(String newTag, List<String> itemIds) onCreateTag;

  const _TagPickerSheet({
    required this.initiallySelected,
    required this.availableTags,
    required this.allItems,
    required this.onCreateTag,
  });

  @override
  State<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends State<_TagPickerSheet> {
  late Set<String> _selected;
  late List<String> _tags;

  @override
  void initState() {
    super.initState();
    _selected = Set.of(widget.initiallySelected);
    _tags = List.of(widget.availableTags);
  }

  Future<void> _createTag() async {
    final created = await showDialog<_NewTagResult>(
      context: context,
      builder: (ctx) => _NewTagDialog(allItems: widget.allItems),
    );
    if (created == null) return;
    await widget.onCreateTag(created.tagName, created.itemIds);
    setState(() {
      if (!_tags.contains(created.tagName)) _tags.add(created.tagName);
      _selected.add(created.tagName);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select tags',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ..._tags.map((t) => CheckboxListTile(
                  value: _selected.contains(t),
                  title: Text(t),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _selected.add(t);
                      } else {
                        _selected.remove(t);
                      }
                    });
                  },
                )),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Create new tag'),
              onTap: _createTag,
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(_selected.toList()),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewTagResult {
  final String tagName;
  final List<String> itemIds;
  _NewTagResult(this.tagName, this.itemIds);
}

class _NewTagDialog extends StatefulWidget {
  final List<DecryptedVaultItem> allItems;
  const _NewTagDialog({required this.allItems});

  @override
  State<_NewTagDialog> createState() => _NewTagDialogState();
}

class _NewTagDialogState extends State<_NewTagDialog> {
  final _nameCtrl = TextEditingController();
  final Set<String> _selectedItemIds = {};

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Tag'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
              'Tag Name',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                hintText: 'e.g. KP',
              ),
            ),
            const SizedBox(height: 12),
            const Text('Also assign to:',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            SizedBox(
              height: 200,
              child: ListView(
                shrinkWrap: true,
                children: widget.allItems
                    .map((item) => CheckboxListTile(
                          dense: true,
                          value: _selectedItemIds.contains(item.id),
                          title: Text(item.title),
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                _selectedItemIds.add(item.id);
                              } else {
                                _selectedItemIds.remove(item.id);
                              }
                            });
                          },
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final parsed = parseTags(_nameCtrl.text);
            if (parsed.isEmpty) return;
            Navigator.of(context).pop(
              _NewTagResult(parsed.first, _selectedItemIds.toList()),
            );
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}