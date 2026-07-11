import 'package:flutter/material.dart';

class MismatchRichText extends StatelessWidget {
  final String user;
  final String expected;
  final bool showSpaces;
  final TextStyle? baseStyle;

  const MismatchRichText({
    super.key,
    required this.user,
    required this.expected,
    this.showSpaces = true,
    this.baseStyle,
  });

  @override
  Widget build(BuildContext context) {
    final style = baseStyle ??
        Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800) ??
        const TextStyle(fontSize: 22, fontWeight: FontWeight.w800);

    final spans = _buildSpans(context, user, expected, style);
    return RichText(text: TextSpan(style: style, children: spans));
  }

  static const _apostrophes = {"'", "`", "’", "ʼ", "´", "ˈ"};

  bool _isApostrophe(String ch) => _apostrophes.contains(ch);

  bool _isOptionalPunct(String ch) => ch == ',' || ch == '.' || ch == '?' || ch == '!' || ch == '…';

  bool _eq(String a, String b) {
    if (a == b) return true;
    if (_isApostrophe(a) && _isApostrophe(b)) return true;
    return false;
  }

  String _vis(String ch) {
    if (ch == ' ') return '␣';
    if (ch == '\n') return '↵';
    if (ch == '\t') return '⇥';
    return ch;
  }

  List<TextSpan> _buildSpans(BuildContext context, String u, String e, TextStyle style) {
    final cs = Theme.of(context).colorScheme;
    final ok = style.copyWith(color: Colors.green);
    final bad = style.copyWith(color: cs.error);
    final warn = style.copyWith(color: Colors.amber);

    final out = <TextSpan>[];

    var i = 0;
    var j = 0;

    while (i < u.length || j < e.length) {
      final hasU = i < u.length;
      final hasE = j < e.length;

      final uc = hasU ? u[i] : '';
      final ec = hasE ? e[j] : '';

      if (!showSpaces && (uc == ' ' || ec == ' ')) {
        if (hasU && uc == ' ') i++;
        if (hasE && ec == ' ') j++;
        continue;
      }

      if (hasU && hasE && _eq(uc, ec)) {
        out.add(TextSpan(text: _vis(uc), style: ok));
        i++;
        j++;
        continue;
      }

      if (hasE && _isOptionalPunct(ec) && (!hasU || !_eq(uc, ec))) {
        out.add(TextSpan(text: _vis(ec), style: warn));
        j++;
        continue;
      }

      if (hasU && _isOptionalPunct(uc) && (!hasE || !_eq(uc, ec))) {
        out.add(TextSpan(text: _vis(uc), style: ok));
        i++;
        continue;
      }

      if (!hasU && hasE) {
        out.add(TextSpan(text: '_', style: bad));
        j++;
        continue;
      }

      if (hasU && !hasE) {
        out.add(TextSpan(text: _vis(uc), style: bad));
        i++;
        continue;
      }

      out.add(TextSpan(text: uc.isEmpty ? '_' : _vis(uc), style: bad));
      i++;
      j++;
    }

    if (out.isEmpty) {
      out.add(TextSpan(text: '—', style: bad));
    }

    return out;
  }
}