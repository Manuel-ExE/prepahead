import 'package:flutter/material.dart';

import '../app_palette.dart';

/// Shared renderer for a question's text, used by every study mode (practice,
/// timed mocks, the full UTME simulator, session review, results and
/// bookmarks) so a question reads identically wherever it appears.
///
/// It handles three defects found in the bundled bank, all without inventing
/// content:
///
///  * **Comprehension passages** stored inline are split out and shown in a
///    clearly separated card above the question.
///  * **Target words** marked with `**word**` (the bundle's "underlined word"
///    convention) are rendered as a highlighted, underlined word instead of
///    showing literal asterisks.
///  * **Powers** written as `^2` are converted to real superscript characters.
///    Ambiguous plain forms such as `x2` are left exactly as written, because
///    converting them would be guessing at the author's intent.
class QuestionContent {
  const QuestionContent({
    required this.question,
    this.instruction,
    this.passage,
  });

  /// The question itself. When there is no separate passage this holds the full
  /// text exactly as bundled.
  final String question;

  /// A leading instruction, e.g. "Read the passage and answer the question."
  final String? instruction;

  /// A comprehension passage recovered from the question text, if any.
  final String? passage;

  bool get hasPassage => passage != null && passage!.trim().isNotEmpty;
}

final RegExp _passageIntro = RegExp(
  r'^read the passage and answer the question\.?$',
  caseSensitive: false,
);

/// Splits a bundled question's raw text into an optional instruction, an
/// optional comprehension passage and the question proper.
///
/// This only *rearranges* text that is already present; it never adds words, so
/// the result stays traceable to the bundle.
QuestionContent splitQuestionContent(String raw) {
  final normalized = raw.replaceAll('\r\n', '\n').trim();
  final paragraphs = normalized
      .split(RegExp(r'\n\s*\n'))
      .map((paragraph) => paragraph.trim())
      .where((paragraph) => paragraph.isNotEmpty)
      .toList(growable: false);
  if (paragraphs.length >= 3 && _passageIntro.hasMatch(paragraphs.first)) {
    final question = paragraphs.last;
    final passage = paragraphs.sublist(1, paragraphs.length - 1).join('\n\n');
    if (passage.trim().isNotEmpty && question.trim().isNotEmpty) {
      return QuestionContent(
        question: question,
        instruction: paragraphs.first,
        passage: passage,
      );
    }
  }
  return QuestionContent(question: normalized);
}

const Map<String, String> _superscripts = <String, String>{
  '0': '⁰',
  '1': '¹',
  '2': '²',
  '3': '³',
  '4': '⁴',
  '5': '⁵',
  '6': '⁶',
  '7': '⁷',
  '8': '⁸',
  '9': '⁹',
  '+': '⁺',
  '-': '⁻',
  '=': '⁼',
  '(': '⁽',
  ')': '⁾',
  'n': 'ⁿ',
  'i': 'ⁱ',
  'x': 'ˣ',
  'y': 'ʸ',
  '/': '⁄',
};

final RegExp _caretExponent = RegExp(r'\^\(([^()]*)\)|\^([0-9nixy=+\-])');

/// Converts unambiguous `^n` exponents to superscript characters.
///
/// Only `^`-prefixed exponents are converted. Plain forms such as `x2` or `cm3`
/// are left untouched — the author might have meant a coefficient — so the
/// renderer never guesses an operator.
String formatQuestionMath(String text) {
  return text.replaceAllMapped(_caretExponent, (match) {
    final grouped = match.group(1);
    final exponent = grouped ?? match.group(2)!;
    final characters = exponent.split('');
    if (characters.any((character) => !_superscripts.containsKey(character))) {
      return match.group(0)!;
    }
    return characters.map((character) => _superscripts[character]!).join();
  });
}

final RegExp _emphasis = RegExp(r'\*\*(.+?)\*\*');

const TextStyle _emphasisStyle = TextStyle(
  fontWeight: FontWeight.w800,
  decoration: TextDecoration.underline,
  decorationThickness: 2,
  backgroundColor: AppPalette.sky,
);

/// Builds text spans, turning `**word**` into a highlighted target word and
/// applying [formatQuestionMath]. Any surrounding [base] style is inherited.
List<InlineSpan> buildQuestionSpans(String text, {TextStyle? base}) {
  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in _emphasis.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(
          text: formatQuestionMath(text.substring(cursor, match.start)),
          style: base,
        ),
      );
    }
    spans.add(
      TextSpan(
        text: formatQuestionMath(match.group(1)!),
        style: (base ?? const TextStyle()).merge(_emphasisStyle),
      ),
    );
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(
      TextSpan(text: formatQuestionMath(text.substring(cursor)), style: base),
    );
  }
  if (spans.isEmpty) {
    spans.add(TextSpan(text: '', style: base));
  }
  return spans;
}

/// Renders a question's text with passage, target-word and maths handling.
///
/// [prefix] is shown before the question on the same line (for example a review
/// list's `"12. "`); [style] is inherited as the base text style.
class QuestionText extends StatelessWidget {
  const QuestionText({
    super.key,
    required this.text,
    this.prefix,
    this.style,
    this.textAlign,
  });

  final String text;
  final String? prefix;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final content = splitQuestionContent(text);
    final question = Text.rich(
      TextSpan(
        children: [
          if (prefix != null && prefix!.isNotEmpty)
            TextSpan(text: prefix, style: style),
          ...buildQuestionSpans(content.question, base: style),
        ],
      ),
      style: style,
      textAlign: textAlign,
    );
    if (!content.hasPassage) return question;

    final instruction = content.instruction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (instruction != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(
              TextSpan(children: buildQuestionSpans(instruction)),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: AppPalette.mutedInk,
              ),
            ),
          ),
        _PassageCard(passage: content.passage!, baseStyle: style),
        const SizedBox(height: 14),
        question,
      ],
    );
  }
}

/// Renders inline answer-option text with the same safe emphasis and math rules
/// as [QuestionText], without passage splitting.
class QuestionOptionText extends StatelessWidget {
  const QuestionOptionText({
    super.key,
    required this.text,
    this.prefix,
    this.style,
    this.textAlign,
  });

  final String text;
  final String? prefix;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        if (prefix != null && prefix!.isNotEmpty)
          TextSpan(text: prefix, style: style),
        ...buildQuestionSpans(text, base: style),
      ],
    ),
    style: style,
    textAlign: textAlign,
  );
}

class _PassageCard extends StatelessWidget {
  const _PassageCard({required this.passage, this.baseStyle});

  final String passage;
  final TextStyle? baseStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppPalette.surface,
        border: Border.all(color: AppPalette.outline),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PASSAGE',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: AppPalette.mutedInk,
            ),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: buildQuestionSpans(passage, base: baseStyle)),
            style: baseStyle?.copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }
}
