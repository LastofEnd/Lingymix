class GapParseResult {
  final String shown;
  final List<String> answers;
  GapParseResult(this.shown, this.answers);
}

GapParseResult parseGap(String s) {
  final reg = RegExp(r'\*\*(.+?)\*\*');
  final answers = <String>[];
  final shown = s.replaceAllMapped(reg, (m) {
    answers.add(m.group(1) ?? '');
    return '____';
  });
  return GapParseResult(shown, answers);
}

int countGapMarks(String s) {
  final reg = RegExp(r'\*\*(.+?)\*\*');
  return reg.allMatches(s).length;
}
