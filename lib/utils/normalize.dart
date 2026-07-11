String normalizeAnswer(
  String s, {
  required bool ignoreCase,
  required bool collapseSpaces,
}) {
  var t = s.trim();
  if (collapseSpaces) {
    t = t.replaceAll(RegExp(r'\s+'), ' ');
  }
  if (ignoreCase) {
    t = t.toLowerCase();
  }
  return t;
}
