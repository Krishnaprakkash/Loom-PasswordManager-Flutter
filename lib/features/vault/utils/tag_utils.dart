List<String> parseTags(String input) {
  return input
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .map((t) => t.startsWith('@') ? t : '@$t')
      .toList();
}