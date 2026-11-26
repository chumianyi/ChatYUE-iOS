import 'package:flutter/material.dart';

import 'chat_page.dart';
import 'models.dart';
import 'store.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onOpenAccount;
  const HomePage({super.key, required this.onOpenAccount});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ChatSession> _filter(List<ChatSession> all) {
    if (_query.trim().isEmpty) return all;
    final String q = _query.toLowerCase();
    return all.where((ChatSession s) {
      return s.displayTitle.toLowerCase().contains(q) || s.preview.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openChat(ChatSession session) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext ctx) => ChatPage(session: session)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _newChat() async {
    final AppState state = AppScope.of(context);
    final ChatSession s = state.newChat();
    await _openChat(s);
  }

  Future<void> _rename(ChatSession s) async {
    final TextEditingController c = TextEditingController(text: s.displayTitle);
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('重命名会话'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(hintText: '会话标题'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    c.dispose();
    if (v != null && v.isNotEmpty) {
      s.title = v;
      AppScope.of(context).touch(s);
      setState(() {});
    }
  }

  Future<void> _delete(ChatSession s) async {
    final bool ok = await confirmDialog(context, '删除会话', '删除「${s.displayTitle}」？手机上的记录会被移除。', ok: '删除');
    if (!ok) return;
    AppScope.of(context).deleteSession(s.id);
    setState(() {});
  }

  Future<void> _menu(ChatSession s) async {
    await showGlassSheet<void>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    s.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (s.isCloud) const GlassPill(text: '云端', icon: Icons.cloud_done_rounded),
              ],
            ),
          ),
          SettingTile(
            icon: Icons.edit_rounded,
            title: '重命名',
            subtitle: '只改本地显示，不改服务端记录',
            onTap: () {
              Navigator.pop(context);
              _rename(s);
            },
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: '删除会话',
            subtitle: s.isCloud ? '下次登录会从云端重新同步' : '本地会话，删除后不可恢复',
            iconColor: Theme.of(context).colorScheme.error,
            onTap: () {
              Navigator.pop(context);
              _delete(s);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final ColorScheme cs = Theme.of(context).colorScheme;
    final List<ChatSession> list = _filter(state.sessions);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newChat,
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_rounded),
        label: const Text('新对话', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: <Widget>[
          PageHeader(
            title: 'ChatYUE',
            subtitle: state.auth.isLoggedIn
                ? '3.1 · ${state.auth.displayName} · ${state.sessions.length} 个会话'
                : '3.1 · iOS · 未登录',
            showMark: true,
            actions: <Widget>[
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: GestureDetector(
                  onTap: widget.onOpenAccount,
                  child: _AccountButton(auth: state.auth),
                ),
              ),
            ],
          ),
          Expanded(
            child: PageBody(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (!state.auth.isLoggedIn) ...<Widget>[
                    GlassCard(
                      strong: true,
                      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: cs.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.lock_open_rounded, color: cs.primary, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text('登录后使用 ChatYUE TCP',
                                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text('账号密码注册/登录，自动同步云端会话',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          TextButton(onPressed: widget.onOpenAccount, child: const Text('去登录')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _search,
                    onChanged: (String v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: '搜索会话',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Text('最近对话', style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      Text('${list.length} 个',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: list.isEmpty
                        ? EmptyState(
                            icon: _query.isEmpty ? Icons.forum_outlined : Icons.search_off_rounded,
                            title: _query.isEmpty ? '还没有对话' : '没有匹配的会话',
                            subtitle: _query.isEmpty ? '点右下角「新对话」，或者先登录同步云端记录。' : '换个关键词试试。',
                            action: _query.isEmpty
                                ? FilledButton.icon(
                                    onPressed: _newChat,
                                    icon: const Icon(Icons.add_rounded),
                                    label: const Text('开始对话'),
                                  )
                                : null,
                          )
                        : ListView.separated(
                            padding: EdgeInsets.zero,
                            itemCount: list.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              final ChatSession s = list[index];
                              return Dismissible(
                                key: ValueKey<String>(s.id),
                                direction: DismissDirection.endToStart,
                                confirmDismiss: (_) async {
                                  return confirmDialog(context, '删除会话', '删除「${s.displayTitle}」？', ok: '删除');
                                },
                                onDismissed: (_) {
                                  state.deleteSession(s.id);
                                  setState(() {});
                                },
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 24),
                                  decoration: BoxDecoration(
                                    color: cs.error.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                                ),
                                child: _SessionTile(
                                  session: s,
                                  onTap: () => _openChat(s),
                                  onLongPress: () => _menu(s),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountButton extends StatelessWidget {
  final AuthState auth;
  const _AccountButton({required this.auth});

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    if (!auth.isLoggedIn) {
      return Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
          shape: BoxShape.circle,
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: Icon(Icons.person_outline_rounded, color: cs.onSurfaceVariant, size: 21),
      );
    }
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: <Color>[cs.primary, Color.lerp(cs.primary, const Color(0xFFFF7EB3), 0.5)!],
        ),
      ),
      child: Text(auth.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
    );
  }
}

class _SessionTile extends StatelessWidget {
  final ChatSession session;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _SessionTile({required this.session, required this.onTap, required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onLongPress: onLongPress,
        child: Row(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    cs.primary.withValues(alpha: 0.22),
                    Color.lerp(cs.primary, const Color(0xFFFF7EB3), 0.5)!.withValues(alpha: 0.18),
                  ],
                ),
                border: Border.all(color: cs.primary.withValues(alpha: 0.16)),
              ),
              child: Icon(
                session.isCloud ? Icons.cloud_queue_rounded : Icons.chat_bubble_outline_rounded,
                color: cs.primary,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          session.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(formatSessionTime(session.updatedAt),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    session.preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
