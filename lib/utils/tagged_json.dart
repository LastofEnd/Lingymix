import 'dart:convert';

class TaggedBlock {
  final String tag;
  final dynamic jsonValue;
  TaggedBlock(this.tag, this.jsonValue);
}

List<TaggedBlock> parseTaggedJsonBlocks(String content) {
  final lines = content.split('\n');
  final blocks = <TaggedBlock>[];
  String? currentTag;
  final buffer = StringBuffer();

  void flush() {
    if (currentTag == null) return;
    final raw = buffer.toString().trim();
    if (raw.isEmpty) {
      currentTag = null;
      buffer.clear();
      return;
    }
    final v = jsonDecode(raw);
    blocks.add(TaggedBlock(currentTag!, v));
    currentTag = null;
    buffer.clear();
  }

  for (final line in lines) {
    final t = line.trim();
    final isTag = RegExp(r'^#.+#$').hasMatch(t);
    if (isTag) {
      flush();
      currentTag = t.substring(1, t.length - 1);
      continue;
    }
    if (currentTag != null) {
      buffer.writeln(line);
    }
  }
  flush();
  return blocks;
}
