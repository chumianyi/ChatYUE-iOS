import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'account_page.dart';
import 'message_bubble.dart';
import 'models.dart';
import 'net.dart';
import 'store.dart';
import 'widgets.dart';

class ChatPage extends StatefulWidget {
  final ChatSession session;
  const ChatPage({super.key, required this.session});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();

  late AppState _state;
  bool _initialized = false;

  bool _streaming = false;
  ChatHandle? _handle;
  ChatMessage? _bot;
  Timer? _flushTimer;
  String _pendingContent = '';
  String _pendingReasoning = '';
  String? _imagePath;

  bool _search = true;
  ChatMode _mode = ChatMode.thinking;

  ChatSession get session => widget.session;

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _state = AppScope.of(context);
    _search = _state.settings.bingSearch;
    _mode = _state.settings.defaultMode;
  }

  @override
  void dispose() {
    _flushTimer?.cancel();
    _handle?.close();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _openAccount() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext ctx) => const AccountPage(embedded: false)),
    );
    if (mounted) setState(() {});
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final ScrollPosition p = _scroll.position;
      if (!force && p.maxScrollExtent - p.pixels > 260) return;
      _scroll.animateTo(
        p.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _scheduleFlush() {
    _flushTimer?.cancel();
    _flushTimer = Timer(const Duration(milliseconds: 55), _flushPending);
  }

  void _flushPending() {
    final ChatMessage? bot = _bot;
    if (bot == null) return;
    if (_pendingContent.isNotEmpty) {
      bot.content += _pendingContent;
      _pendingContent = '';
    }
    if (_pendingReasoning.isNotEmpty) {
      bot.reasoning += _pendingReasoning;
      _pendingReasoning = '';
    }
    if (mounted) {
      setState(() {});
      _scrollToBottom();
    }
  }

  Future<void> _send({String? textOverride, bool regenerate = false}) async {
    if (_streaming) return;

    if (!_state.auth.isLoggedIn) {
      await _openAccount();
      if (!mounted || !_state.auth.isLoggedIn) return;
    }

    String content = (textOverride ?? _input.text).trim();
    final String? image = _imagePath;
    List<String> attachments = image == null ? <String>[] : <String>[image];

    if (regenerate) {
      while (session.messages.isNotEmpty && !session.messages.last.isUser) {
        session.messages.removeLast();
      }
      if (session.messages.isEmpty) {
        showToast(context, '没有可以重新生成的内容');
        return;
      }
      content = session.messages.last.content.trim();
      attachments = session.messages.last.attachments;
      if (content.isEmpty) {
        showToast(context, '这条消息没有文字，无法重新生成');
        return;
      }
    } else {
      if (content.isEmpty) {
        if (image != null) {
          showToast(context, '图片不会上传到服务器，请用文字描述图片内容');
        }
        return;
      }
      session.messages.add(ChatMessage.user(content, attachments: attachments));
      session.autoTitle();
      _input.clear();
      _imagePath = null;
    }

    final ChatMessage bot = ChatMessage.assistant(streaming: true);
    session.messages.add(bot);
    _bot = bot;
    _pendingContent = '';
    _pendingReasoning = '';
    _streaming = true;
    session.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _state.touch(session);
    setState(() {});
    _scrollToBottom(force: true);

    final bool regen = regenerate && session.remoteId != null;
    final StringBuffer sys = StringBuffer();
    final String custom = session.systemPrompt.trim().isNotEmpty
        ? session.systemPrompt.trim()
        : _state.settings.systemPrompt.trim();
    if (custom.isNotEmpty) sys.write(custom);
    sys.write('\n\n当前时间：${DateTime.now().toString().substring(0, 16)}。默认使用简体中文回答，除非用户明确要求其他语言。');
    if (attachments.isNotEmpty) {
      sys.write('\n\n用户附加了文件：${attachments.map((String e) => e.split('/').last).join('、')}。'
          'TCP 通道不会上传图片或文件内容，请只依据用户的文字回答；如果必须看图，请让用户用文字描述。');
    }

    try {
      final ChatHandle handle = await TcpClient.chat(
        cookie: _state.auth.cookie,
        content: content,
        mode: _mode,
        search: _search,
        conversationId: session.remoteId,
        systemPrompt: sys.toString(),
        attachments: attachments,
        regenerate: regen,
      );
      _handle = handle;
      handle.events.listen(
        _onEvent,
        onError: (Object e) {
          _fail(bot, '连接中断：$e');
        },
        onDone: () {
          if (_streaming && _bot == bot && bot.error == null && !bot.stopped) {
            _fail(bot, '连接已断开');
          }
        },
      );
    } catch (e) {
      _fail(bot, e is TcpException ? e.message : '发送失败：$e');
    }
  }

  void _onEvent(ChatEvent event) {
    final ChatMessage? bot = _bot;
    if (bot == null) return;
    switch (event.type) {
      case 'start':
        if (event.conversationId != null && event.conversationId!.isNotEmpty) {
          session.remoteId = event.conversationId;
          _state.touch(session);
        }
        break;
      case 'search':
        bot.searchCount = event.searchCount;
        if (event.error != null && event.error!.isNotEmpty) {
          showToast(context, '联网检索失败：${event.error}');
        } else if (event.searchCount > 0) {
          showToast(context, '已参考 ${event.searchCount} 条 Bing 结果');
        }
        if (mounted) setState(() {});
        break;
      case 'reasoning':
        _pendingReasoning += event.reasoning;
        _scheduleFlush();
        break;
      case 'delta':
        _pendingContent += event.text;
        _scheduleFlush();
        break;
      case 'done':
        if (event.replace && _pendingContent.isEmpty && bot.content.isEmpty) {
          bot.content = event.text;
        }
        if (bot.reasoning.isEmpty && event.reasoning.isNotEmpty) bot.reasoning = event.reasoning;
        if (event.title != null && event.title!.trim().isNotEmpty) session.title = event.title!.trim();
        if (event.conversationId != null && event.conversationId!.isNotEmpty) {
          session.remoteId = event.conversationId;
        }
        _finish(bot, stopped: false);
        break;
      case 'error':
        _fail(bot, event.error ?? '请求失败');
        break;
      case 'closed':
        if (_streaming && _bot == bot && bot.error == null) {
          _finish(bot, stopped: true);
        }
        break;
    }
  }

  void _finish(ChatMessage bot, {required bool stopped}) {
    _flushTimer?.cancel();
    _flushPending();
    bot.streaming = false;
    bot.stopped = stopped;
    _streaming = false;
    _handle = null;
    _bot = null;
    session.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _state.touch(session);
    _state.saveNow();
    if (mounted) setState(() {});
  }

  void _fail(ChatMessage bot, String message) {
    _flushTimer?.cancel();
    _flushPending();
    bot.streaming = false;
    bot.error = message;
    bot.stopped = false;
    _streaming = false;
    _handle?.close();
    _handle = null;
    _bot = null;
    session.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _state.touch(session);
    _state.saveNow();
    if (mounted) setState(() {});
  }

  void _stop() {
    final ChatMessage? bot = _bot;
    _handle?.close();
    _handle = null;
    _streaming = false;
    _flushTimer?.cancel();
    if (bot != null) {
      _flushPending();
      bot.streaming = false;
      bot.stopped = true;
      _bot = null;
    }
    session.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _state.touch(session);
    _state.saveNow();
    if (mounted) setState(() {});
  }

  Future<void> _regenerate() async {
    if (_streaming) return;
    await _send(regenerate: true);
  }

  Future<void> _pickImage() async {
    final String? path = await NativeBridge.pickImage();
    if (path != null && path.isNotEmpty) {
      setState(() => _imagePath = path);
      showToast(context, '图片只在本机预览，TCP 接口不会上传图片内容');
    }
  }

  Future<void> _editSystemPrompt() async {
    final TextEditingController c = TextEditingController(text: session.systemPrompt);
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('本会话系统提示词'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLines: 8,
          minLines: 4,
          maxLength: 4000,
          decoration: const InputDecoration(hintText: '例如：你是一名严谨的 iOS 开发助手……'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    c.dispose();
    if (v == null) return;
    session.systemPrompt = v;
    _state.touch(session);
    showToast(context, '系统提示词已保存');
  }

  Future<void> _rename() async {
    final TextEditingController c = TextEditingController(text: session.displayTitle);
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('重命名会话'),
        content: TextField(controller: c, autofocus: true, maxLength: 60),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    c.dispose();
    if (v != null && v.isNotEmpty) {
      session.title = v;
      _state.touch(session);
      setState(() {});
    }
  }

  Future<void> _clear() async {
    if (_streaming) {
      showToast(context, '请先停止生成');
      return;
    }
    final bool ok = await confirmDialog(
      context,
      '清空当前对话',
      '本地消息会清空；如果这是云端会话，服务端历史不会删除，下一条消息会开启新的云端会话。',
      ok: '清空',
    );
    if (!ok) return;
    session.messages.clear();
    session.remoteId = null;
    session.updatedAt = DateTime.now().millisecondsSinceEpoch;
    _state.touch(session);
    _state.saveNow();
    setState(() {});
  }

  Future<void> _delete() async {
    if (_streaming) {
      showToast(context, '请先停止生成');
      return;
    }
    final bool ok = await confirmDialog(context, '删除会话', '删除「${session.displayTitle}」？', ok: '删除');
    if (!ok) return;
    _state.deleteSession(session.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _menu() async {
    await showGlassSheet<void>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(session.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                if (session.isCloud) const GlassPill(text: '云端已同步', icon: Icons.cloud_done_rounded),
              ],
            ),
          ),
          SettingTile(
            icon: Icons.psychology_alt_outlined,
            title: '本会话系统提示词',
            subtitle: session.systemPrompt.isEmpty ? '未设置，使用全局设置' : '已设置 ${session.systemPrompt.length} 字',
            onTap: () {
              Navigator.pop(context);
              _editSystemPrompt();
            },
          ),
          SettingTile(
            icon: Icons.title_rounded,
            title: '重命名会话',
            onTap: () {
              Navigator.pop(context);
              _rename();
            },
          ),
          SettingTile(
            icon: Icons.cleaning_services_outlined,
            title: '清空当前对话',
            subtitle: '本地清空，云端历史不删除',
            onTap: () {
              Navigator.pop(context);
              _clear();
            },
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: '删除会话',
            iconColor: Theme.of(context).colorScheme.error,
            onTap: () {
              Navigator.pop(context);
              _delete();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool logged = _state.auth.isLoggedIn;
    final String subtitle = _streaming
        ? '正在生成…'
        : '${_mode.label} · ${_search ? 'Bing 联网' : '不联网'}${logged ? '' : ' · 未登录'}';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: <Widget>[
          PageHeader(
            title: session.displayTitle,
            subtitle: subtitle,
            leading: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            ),
            actions: <Widget>[
              IconButton(onPressed: _menu, icon: const Icon(Icons.more_horiz_rounded)),
            ],
          ),
          Expanded(
            child: PageBody(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: session.messages.isEmpty
                  ? _Welcome(
                      logged: logged,
                      onLogin: _openAccount,
                      onSuggestion: (String text) {
                        _input.text = text;
                        _input.selection = TextSelection.collapsed(offset: text.length);
                        _focus.requestFocus();
                      },
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.only(bottom: 8),
                      itemCount: session.messages.length,
                      itemBuilder: (BuildContext context, int index) {
                        final ChatMessage m = session.messages[index];
                        final bool lastAssistant = !m.isUser && index == session.messages.length - 1;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: MessageBubble(
                            message: m,
                            modelLabel: _mode.label,
                            onRegenerate: lastAssistant && !m.streaming ? _regenerate : null,
                            onRetry: m.error != null && lastAssistant ? _regenerate : null,
                          ),
                        );
                      },
                    ),
            ),
          ),
          _Composer(
            input: _input,
            focus: _focus,
            streaming: _streaming,
            search: _search,
            mode: _mode,
            imagePath: _imagePath,
            onSend: _send,
            onStop: _stop,
            onAttach: _pickImage,
            onRemoveImage: () => setState(() => _imagePath = null),
            onToggleSearch: () {
              setState(() => _search = !_search);
              _state.setSettings(_state.settings.copyWith(bingSearch: _search));
              NativeBridge.haptic();
            },
            onToggleMode: () {
              setState(() => _mode = _mode == ChatMode.thinking ? ChatMode.fast : ChatMode.thinking);
              _state.setSettings(_state.settings.copyWith(defaultMode: _mode));
              NativeBridge.haptic();
            },
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  final bool logged;
  final VoidCallback onLogin;
  final ValueChanged<String> onSuggestion;
  const _Welcome({required this.logged, required this.onLogin, required this.onSuggestion});

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final List<String> tips = <String>[
      '用三句话解释 TCP 和 HTTP 的区别',
      '帮我写一个 iOS 快捷指令的构思',
      '搜索今天的科技新闻并总结',
      '给我一个 Miuix 风格的学习计划',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(6, 40, 6, 20),
      children: <Widget>[
        Center(
          child: Column(
            children: <Widget>[
              const LogoMark(size: 74),
              const SizedBox(height: 16),
              Text('开始新的对话', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                logged ? '已连接 ChatYUE TCP · 历史会自动同步到云端' : '先登录 ChatYUE 账号，才能使用内置 TCP 模型',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              if (!logged) ...<Widget>[
                const SizedBox(height: 14),
                FilledButton.icon(onPressed: onLogin, icon: const Icon(Icons.login_rounded), label: const Text('登录 / 注册')),
              ],
            ],
          ),
        ),
        const SizedBox(height: 30),
        ...tips.map((String t) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                onTap: () => onSuggestion(t),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.auto_awesome_rounded, size: 18, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t, style: Theme.of(context).textTheme.bodyMedium)),
                    Icon(Icons.north_east_rounded, size: 16, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            )),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController input;
  final FocusNode focus;
  final bool streaming;
  final bool search;
  final ChatMode mode;
  final String? imagePath;
  final Future<void> Function({String? textOverride, bool regenerate}) onSend;
  final VoidCallback onStop;
  final VoidCallback onAttach;
  final VoidCallback onRemoveImage;
  final VoidCallback onToggleSearch;
  final VoidCallback onToggleMode;

  const _Composer({
    required this.input,
    required this.focus,
    required this.streaming,
    required this.search,
    required this.mode,
    required this.imagePath,
    required this.onSend,
    required this.onStop,
    required this.onAttach,
    required this.onRemoveImage,
    required this.onToggleSearch,
    required this.onToggleMode,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: GlassCard(
        radius: 28,
        strong: true,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (imagePath != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                child: Row(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(imagePath!),
                        width: 58,
                        height: 58,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 58,
                          height: 58,
                          color: cs.surfaceContainerHighest,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '图片仅本机预览，TCP 不会上传图片内容',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, height: 1.4),
                      ),
                    ),
                    IconButton(onPressed: onRemoveImage, icon: const Icon(Icons.close_rounded, size: 18)),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                IconButton(
                  tooltip: '添加图片',
                  onPressed: onAttach,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  color: cs.onSurfaceVariant,
                ),
                Expanded(
                  child: TextField(
                    controller: input,
                    focusNode: focus,
                    minLines: 1,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(fontSize: 15, height: 1.4),
                    decoration: InputDecoration(
                      hintText: '输入消息…',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                _ToolPill(
                  icon: Icons.travel_explore_rounded,
                  active: search,
                  onTap: onToggleSearch,
                  tooltip: search ? 'Bing 联网已开启' : '开启 Bing 联网',
                ),
                _ToolPill(
                  text: mode.label,
                  active: mode == ChatMode.fast,
                  onTap: onToggleMode,
                  tooltip: '切换思考 / 快速',
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 42,
                  height: 42,
                  child: IconButton.filled(
                    onPressed: streaming ? onStop : () => onSend(),
                    style: IconButton.styleFrom(
                      backgroundColor: streaming ? cs.error : cs.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(streaming ? Icons.stop_rounded : Icons.arrow_upward_rounded),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolPill extends StatelessWidget {
  final IconData? icon;
  final String? text;
  final bool active;
  final VoidCallback onTap;
  final String tooltip;
  const _ToolPill({this.icon, this.text, required this.active, required this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          margin: const EdgeInsets.only(right: 2),
          decoration: BoxDecoration(
            color: active ? cs.primary.withValues(alpha: 0.14) : cs.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: active ? cs.primary.withValues(alpha: 0.3) : cs.outlineVariant.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) Icon(icon, size: 17, color: active ? cs.primary : cs.onSurfaceVariant),
              if (icon != null && text != null) const SizedBox(width: 3),
              if (text != null)
                Text(text!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: active ? cs.primary : cs.onSurfaceVariant,
                    )),
            ],
          ),
        ),
      ),
    );
  }
}
