import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_theme.dart';

class TagFilterPill extends StatelessWidget {
  final List<String> selectedTags;
  final List<String> availableTags;
  final ValueChanged<List<String>> onChanged;

  const TagFilterPill({
    super.key,
    required this.selectedTags,
    required this.availableTags,
    required this.onChanged,
  });

  Future<void> _openPicker(BuildContext context) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => _TagFilterDialog(
        initiallySelected: selectedTags,
        availableTags: availableTags,
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final label = selectedTags.isEmpty
        ? 'All'
        : selectedTags.length == 1
            ? selectedTags.first
            : '${selectedTags.length} tags';

    return Semantics(
      button: true,
      label: 'Filter by tag',
      child: Material(
        color: AppTheme.fieldBg(context),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openPicker(context),
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 110,
              maxWidth: 160,
              minHeight: 48,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(label, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagFilterDialog extends StatefulWidget {
  final List<String> initiallySelected;
  final List<String> availableTags;

  const _TagFilterDialog({
    required this.initiallySelected,
    required this.availableTags,
  });

  @override
  State<_TagFilterDialog> createState() => _TagFilterDialogState();
}

class _TagFilterDialogState extends State<_TagFilterDialog> {
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = Set.of(widget.initiallySelected);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Filter by tag'),
      content: SizedBox(
        width: 320,
        child: widget.availableTags.isEmpty
            ? const Text('No tags yet.')
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: widget.availableTags
                      .map((t) => CheckboxListTile(
                            value: _selected.contains(t),
                            title: Text(t),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selected.add(t);
                                } else {
                                  _selected.remove(t);
                                }
                              });
                            },
                          ))
                      .toList(),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => setState(() => _selected.clear()),
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(widget.initiallySelected),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_selected.toList()),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}