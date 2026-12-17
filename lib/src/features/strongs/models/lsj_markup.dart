import 'package:equatable/equatable.dart';

/// A piece of an LSJ entry with one style. A [cite] run is a source mark
/// (`Refs 5th c.BC+`) whose [detail] lists the authors and works.
class LsjRun extends Equatable {
  const LsjRun(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.detail,
  });

  final String text;
  final bool bold;
  final bool italic;

  /// For a citation: what it stands for, shown when it is tapped.
  final String? detail;

  bool get isCitation => detail != null;

  @override
  List<Object?> get props => [text, bold, italic, detail];
}

/// One paragraph of an entry; [level] (0-4) is how far it is indented.
class LsjParagraph extends Equatable {
  const LsjParagraph(this.level, this.runs);

  final int level;
  final List<LsjRun> runs;

  @override
  List<Object?> get props => [level, runs];
}

const _boldOn = 0x01;
const _boldOff = 0x02;
const _citeStart = 0x03;
const _citeEnd = 0x04;
const _citeDetail = 0x05;
const _italicOn = 0x0b;
const _italicOff = 0x0c;

/// Reads the compact entry markup written by `tool/strongs/build_lsj.py`:
/// paragraphs are lines that start with their indent level; control
/// characters switch bold and italic and wrap citations.
List<LsjParagraph> parseLsjEntry(String markup) {
  final paragraphs = <LsjParagraph>[];
  for (final line in markup.split('\n')) {
    if (line.isEmpty) continue;
    final first = line.codeUnitAt(0);
    final hasLevel = first >= 0x30 && first <= 0x34;
    final level = hasLevel ? first - 0x30 : 0;
    final runs = _parseRuns(hasLevel ? line.substring(1) : line);
    if (runs.isNotEmpty) paragraphs.add(LsjParagraph(level, runs));
  }
  return paragraphs;
}

List<LsjRun> _parseRuns(String line) {
  final runs = <LsjRun>[];
  final buffer = StringBuffer();
  var bold = false;
  var italic = false;
  var inCitation = false;
  var inDetail = false;
  final label = StringBuffer();
  final detail = StringBuffer();

  void flush() {
    if (buffer.isEmpty) return;
    runs.add(LsjRun(buffer.toString(), bold: bold, italic: italic));
    buffer.clear();
  }

  for (final unit in line.runes) {
    if (inCitation) {
      if (unit == _citeEnd) {
        runs.add(LsjRun(label.toString(), detail: detail.toString()));
        label.clear();
        detail.clear();
        inCitation = false;
        inDetail = false;
      } else if (unit == _citeDetail) {
        inDetail = true;
      } else {
        (inDetail ? detail : label).writeCharCode(unit);
      }
      continue;
    }
    switch (unit) {
      case _boldOn:
        flush();
        bold = true;
      case _boldOff:
        flush();
        bold = false;
      case _italicOn:
        flush();
        italic = true;
      case _italicOff:
        flush();
        italic = false;
      case _citeStart:
        flush();
        inCitation = true;
      default:
        buffer.writeCharCode(unit);
    }
  }
  flush();
  return runs;
}
