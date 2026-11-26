import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'markdown.dart';
import 'models.dart';
import 'widgets.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final String modelLabel;
  final VoidCallback? onRegenerate;
  final VoidCallback? onRetry;

  const MessageBubble({
    super.key,
    required this.message,
    required this.modelLabel,
    this.onRegenerate,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (message.isUser) return _user(context);
    return _assistant(context);
  }

  Widget _user(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[cs.primary, Color.lerp(cs.primary, const Color(0xFFFF7EB3), 0.45)!],
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(color: cs.primary.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (message.attachments.isNotEmpty) ...<Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.image_outlined, size: 14, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(
                      message.attachments.map((String e) => e.split('/').last).join('、'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              SelectableText(
                message.content,
                style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _assistant(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final bool thinking = message.reasoning.trim().isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: LogoMark(size: 30),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('ChatYUE',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    GlassPill(text: modelLabel, icon: Icons.auto_awesome_rounded),
                    const Spacer(),
                    if (message.streaming) LoadingDots(color: cs.primary),
                  ],
                ),
                if (thinking) ...<Widget>[
                  const SizedBox(height: 6),
                  _Reasoning(message: message, streaming: message.streaming),
                ],
                if (message.content.trim().isNotEmpty) ...<Widget>[
                  SizedBox(height: thinking ? 6 : 8),
                  MarkdownText(message.content),
                ] else if (message.streaming) ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Text('正在思考',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(width: 6),
                      const LoadingDots(),
                    ],
                  ),
                ],
                if (message.error != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cs.error.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.error_outline_rounded, size: 17, color: cs.error),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(message.error!,
                              style: TextStyle(color: cs.error, fontSize: 12.5, height: 1.35)),
                        ),
                        if (onRetry != null)
                          TextButton(
                            onPressed: onRetry,
                            style: TextButton.styleFrom(foregroundColor: cs.error),
                            child: const Text('重试', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    if (message.searchCount > 0)
                      GlassPill(
                        text: '已联网 · ${message.searchCount} 条 Bing',
                        icon: Icons.travel_explore_rounded,
                        color: cs.tertiary,
                        filled: true,
                      ),
                    if (message.stopped) ...<Widget>[
                      const SizedBox(width: 6),
                      GlassPill(text: '已停止', icon: Icons.stop_circle_outlined, color: cs.onSurfaceVariant),
                    ],
                    const Spacer(),
                    if (message.content.trim().isNotEmpty)
                      _ActionIcon(
                        icon: Icons.copy_rounded,
                        tooltip: '复制',
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: message.content));
                          if (context.mounted) showToast(context, '已复制');
                        },
                      ),
                    if (onRegenerate != null && !message.streaming)
                      _ActionIcon(
                        icon: Icons.refresh_rounded,
                        tooltip: '重新生成',
                        onTap: onRegenerate!,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Reasoning extends StatefulWidget {
  final ChatMessage message;
  final bool streaming;
  const _Reasoning({required this.message, required this.streaming});

  @override
  State<_Reasoning> createState() => _ReasoningState();
}

class _ReasoningState extends State<_Reasoning> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final int chars = widget.message.reasoning.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Icon(Icons.psychology_alt_outlined, size: 16, color: cs.tertiary),
                const SizedBox(width: 5),
                Text(
                  widget.streaming ? '正在思考…' : '思考过程 · $chars 字',
                  style: TextStyle(fontSize: 12, color: cs.tertiary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 4),
                Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: cs.tertiary),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity, height: 0),
          secondChild: Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: cs.tertiary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.tertiary.withValues(alpha: 0.14)),
            ),
            child: MarkdownText(widget.message.reasoning, scale: 0.92),
          ),
          crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
          sizeCurve: Curves.easeOutCubic,
        ),
      ],
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _ActionIcon({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 17, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
