int levenshtein(String a, String b) {
  final n = a.length;
  final m = b.length;
  if (n == 0) return m;
  if (m == 0) return n;

  final prev = List<int>.generate(m + 1, (i) => i);
  final curr = List<int>.filled(m + 1, 0);

  for (int i = 1; i <= n; i++) {
    curr[0] = i;
    final ca = a.codeUnitAt(i - 1);
    for (int j = 1; j <= m; j++) {
      final cb = b.codeUnitAt(j - 1);
      final cost = (ca == cb) ? 0 : 1;
      final del = prev[j] + 1;
      final ins = curr[j - 1] + 1;
      final sub = prev[j - 1] + cost;
      curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
    }
    for (int j = 0; j <= m; j++) {
      prev[j] = curr[j];
    }
  }
  return prev[m];
}
