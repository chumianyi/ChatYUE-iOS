import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'store.dart';

class MarkdownText extends StatelessWidget {
  final String text;
  final bool selectable;
  final double scale;
  const MarkdownText(this.text, {super.key, this.selectable = true, this.scale = 1.0});

  @override
  Widget build(BuildContext context) {
    final List<Widget> blocks = _parse(context, text);
    if (blocks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < blocks.length; i++) ...<Widget>[
          blocks[i],
          if (i != blocks.length - 1) SizedBox(height: 10 * scale),
        ],
      ],
    );
  }

  List<Widget> _parse(BuildContext context, String src) {
    final List<String> lines = src.replaceAll('\r\n', '\n').split('\n');
    final List<Widget> out = <Widget>[];
    final TextTheme tt = Theme.of(context).textTheme;
    final ColorScheme cs = Theme.of(context).colorScheme;

    int i = 0;
    while (i < lines.length) {
      final String line = lines[i];
      final String trimmed = line.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      if (trimmed.startsWith('```')) {
        final String lang = trimmed.substring(3).trim();
        final StringBuffer code = StringBuffer();
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          code.writeln(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        out.add(_codeBlock(context, code.toString().trimRight(), lang));
        continue;
      }

      final RegExp heading = RegExp(r'^(#{1,6})\s+(.*)$');
      final Match? hm = heading.firstMatch(trimmed);
      if (hm != null) {
        final int level = hm.group(1)!.length;
        final double size = (level == 1 ? 25 : level == 2 ? 21 : level == 3 ? 18 : 16) * scale;
        out.add(Text(
          _plain(hm.group(2)!),
          style: tt.bodyMedium?.copyWith(fontSize: size, fontWeight: FontWeight.w700, height: 1.3),
        ));
        i++;
        continue;
      }

      if (trimmed == '---' || trimmed == '***') {
        out.add(Divider(color: cs.outlineVariant));
        i++;
        continue;
      }

      if (trimmed.startsWith('> ')) {
        final StringBuffer quote = StringBuffer();
        while (i < lines.length && lines[i].trim().startsWith('> ')) {
          if (quote.isNotEmpty) quote.write('\n');
          quote.write(lines[i].trim().substring(2));
          i++;
        }
        out.add(Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(12),
            border: Border(left: BorderSide(color: cs.primary.withValues(alpha: 0.55), width: 3)),
          ),
          child: _rich(context, quote.toString(), italic: true),
        ));
        continue;
      }

      final RegExp bullet = RegExp(r'^([-*+])\s+(.*)$');
      final Match? bm = bullet.firstMatch(trimmed);
      if (bm != null) {
        out.add(_listRow(context, '•', bm.group(2)!, cs.primary));
        i++;
        continue;
      }

      final RegExp ordered = RegExp(r'^(\d+)[.)]\s+(.*)$');
      final Match? om = ordered.firstMatch(trimmed);
      if (om != null) {
        out.add(_listRow(context, '${om.group(1)}.', om.group(2)!, cs.onSurfaceVariant));
        i++;
        continue;
      }

      // 普通段落：连续行合并，遇到空行或新的块级语法停止。
      final StringBuffer para = StringBuffer();
      while (i < lines.length) {
        final String t = lines[i].trim();
        if (t.isEmpty) break;
        if (t.startsWith('```') || t.startsWith('> ') || heading.hasMatch(t) || bullet.hasMatch(t) || ordered.hasMatch(t)) {
          break;
        }
        if (para.isNotEmpty) para.write(' ');
        para.write(t);
        i++;
      }
      if (para.isNotEmpty) out.add(_rich(context, para.toString()));
    }
    return out;
  }

  Widget _codeBlock(BuildContext context, String code, String lang) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (lang.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(lang.toUpperCase(),
                  style: TextStyle(fontSize: 10, letterSpacing: 1, color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              code,
              style: TextStyle(fontFamily: 'Menlo', fontSize: 12.5 * scale, height: 1.45, color: cs.onSurface),
            ),
          ),
        ],
      ),
    );
  }

  Widget _listRow(BuildContext context, String marker, String text, Color markerColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 22,
          child: Text(marker,
              style: TextStyle(color: markerColor, fontWeight: FontWeight.w700, fontSize: 14 * scale)),
        ),
        Expanded(child: _rich(context, text)),
      ],
    );
  }

  Widget _rich(BuildContext context, String text, {bool italic = false}) {
    final TextStyle base = Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontSize: 14.5 * scale,
          height: 1.5,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        );
    final TextSpan span = TextSpan(children: _inline(context, text, base), style: base);
    if (!selectable) return Text.rich(span);
    return SelectableText.rich(span);
  }

  List<InlineSpan> _inline(BuildContext context, String text, TextStyle base) {
    final List<InlineSpan> spans = <InlineSpan>[];
    final RegExp rx = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\[[^\]]+\]\([^)]+\)|\*[^*]+\*)');
    int start = 0;
    for (final Match m in rx.allMatches(text)) {
      if (m.start > start) spans.add(TextSpan(text: text.substring(start, m.start)));
      final String token = m.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: base.copyWith(fontWeight: FontWeight.w700),
        ));
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: base.copyWith(
            fontFamily: 'Menlo',
            fontSize: (base.fontSize ?? 14) * 0.92,
            backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.09),
          ),
        ));
      } else if (token.startsWith('[')) {
        final int mid = token.indexOf('](');
        final String label = token.substring(1, mid);
        final String url = token.substring(mid + 2, token.length - 1);
        spans.add(TextSpan(
          text: label,
          style: base.copyWith(color: Theme.of(context).colorScheme.primary, decoration: TextDecoration.underline),
          recognizer: TapGestureRecognizer()..onTap = () => NativeBridge.openUrl(url),
        ));
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: base.copyWith(fontStyle: FontStyle.italic),
        ));
      }
      start = m.end;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return spans;
  }

  String _plain(String src) => src.replaceAll(RegExp(r'\*\*|`|\*'), '');
}
