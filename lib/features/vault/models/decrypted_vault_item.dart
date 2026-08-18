class DecryptedVaultItem {
  final String id;
  final String title;
  final String username;
  final String password;
  final String notes;
  final List<String> tags;

  DecryptedVaultItem({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.notes,
    this.tags = const [],
  });

  bool matches(String query) {
    final q = query.toLowerCase();
    return title.toLowerCase().contains(q) ||
        username.toLowerCase().contains(q) ||
        notes.toLowerCase().contains(q);
  }

  bool hasTag(String tag) => tags.contains(tag);
}