final List<RegExp> _objectionableContentPatterns = [
  RegExp(r'\b(kys|kill\s+yourself|go\s+die)\b', caseSensitive: false),
  RegExp(
    r'\b(nigg(?:er|a)|fagg?ot|kike|chink|spic|wetback|retard(?:ed)?)\b',
    caseSensitive: false,
  ),
  RegExp(r'\b(rape\s+(?:you|her|him)|csam|child\s*porn)\b',
      caseSensitive: false),
];

/// Checks user-generated post/comment/chat text against baseline safety rules.
bool containsObjectionableUgc(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return false;
  return _objectionableContentPatterns.any((re) => re.hasMatch(trimmed));
}
