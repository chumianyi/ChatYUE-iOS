import 'package:flutter/material.dart';

import 'models.dart';
import 'net.dart';
import 'store.dart';
import 'widgets.dart';

class AccountPage extends StatefulWidget {
  final bool embedded;
  const AccountPage({super.key, this.embedded = true});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _nickname = TextEditingController();

  late AppState _state;
  bool _initialized = false;
  bool _register = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String _progress = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _state = AppScope.of(context);
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final String u = _username.text.trim();
    final String p = _password.text;
    if (u.length < 3 || u.length > 32) {
      setState(() => _error = '用户名需 3–32 位');
      return;
    }
    if (p.length < 6 || p.length > 64) {
      setState(() => _error = '密码需 6–64 位');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _progress = _register ? '正在注册…' : '正在登录…';
    });
    NativeBridge.haptic('medium');

    bool gotAuth = false;
    int conv = 0;
    int msgs = 0;
    try {
      await for (final AuthEvent ev in TcpClient.authenticate(
        register: _register,
        username: u,
        password: p,
        nickname: _nickname.text.trim(),
      )) {
        if (ev.auth != null) {
          gotAuth = true;
          _state.setAuth(ev.auth!);
          conv = ev.conversations;
          msgs = ev.messages;
          setState(() => _progress = '登录成功，正在同步云端会话…');
        }
        if (ev.conversation != null) {
          _state.applyCloud(ev.conversation!);
          conv = ev.conversations;
          msgs = ev.messages;
          setState(() => _progress = '同步会话 $conv 个 · 消息 $msgs 条');
        }
        if (ev.done) {
          conv = ev.conversations;
          msgs = ev.messages;
        }
      }
      if (!mounted) return;
      setState(() {
        _progress = '';
        _busy = false;
      });
      showToast(context, '登录成功 · 同步 $conv 个会话 / $msgs 条消息');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _progress = '';
        _error = gotAuth ? '已登录，但同步失败：${e is TcpException ? e.message : e}' : (e is TcpException ? e.message : '$e');
      });
    }
  }

  Future<void> _sync() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _progress = '正在恢复会话…';
    });
    int conv = 0;
    int msgs = 0;
    try {
      await for (final AuthEvent ev in TcpClient.authenticate(cookie: _state.auth.cookie)) {
        if (ev.auth != null) _state.setAuth(ev.auth!);
        if (ev.conversation != null) {
          _state.applyCloud(ev.conversation!);
          conv = ev.conversations;
          msgs = ev.messages;
          setState(() => _progress = '同步会话 $conv 个 · 消息 $msgs 条');
        }
        if (ev.done) {
          conv = ev.conversations;
          msgs = ev.messages;
        }
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _progress = '';
      });
      showToast(context, '同步完成 · $conv 个会话 / $msgs 条消息');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _progress = '';
        _error = e is TcpException ? e.message : '$e';
      });
    }
  }

  Future<void> _logout() async {
    final bool ok = await confirmDialog(context, '退出登录', 'Cookie 会被注销，本机会话记录保留。', ok: '退出');
    if (!ok) return;
    setState(() => _busy = true);
    await TcpClient.logout(_state.auth.cookie);
    _state.clearAuth();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _progress = '';
    });
    showToast(context, '已退出登录');
  }

  Future<void> _diagnostics() async {
    setState(() => _busy = true);
    final HealthResult h = await TcpClient.health();
    final HealthResult w = await TcpClient.probe();
    if (!mounted) return;
    setState(() => _busy = false);
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('连接诊断'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _diagRow('HTTP 健康检查', h.ok, '${h.message} · ${h.costMs}ms'),
            const SizedBox(height: 10),
            _diagRow('WebSocket TCP', w.ok, '${w.message} · ${w.costMs}ms'),
            const SizedBox(height: 12),
            Text('服务器：103.236.99.177:24512/chatyue',
                style: TextStyle(fontSize: 11.5, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
          ],
        ),
        actions: <Widget>[FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了'))],
      ),
    );
  }

  Widget _diagRow(String label, bool ok, String detail) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded,
            color: ok ? const Color(0xFF16A37B) : Theme.of(context).colorScheme.error, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 2),
              Text(detail, style: const TextStyle(fontSize: 11.5, height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool logged = _state.auth.isLoggedIn;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: <Widget>[
          PageHeader(
            title: '账号',
            subtitle: logged ? '已登录 · ${_state.auth.displayName}' : 'ChatYUE TCP 账号',
            leading: widget.embedded
                ? null
                : IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  ),
            actions: <Widget>[
              if (logged)
                IconButton(
                  tooltip: '退出登录',
                  onPressed: _busy ? null : _logout,
                  icon: const Icon(Icons.logout_rounded, size: 20),
                ),
            ],
          ),
          Expanded(
            child: PageBody(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: <Widget>[
                  if (!logged) _loginView(context) else _loggedView(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginView(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 8),
        GlassCard(
          strong: true,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(
            children: <Widget>[
              const LogoMark(size: 58),
              const SizedBox(height: 14),
              Text('登录 ChatYUE', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                '账号密码由 ChatYUE TCP 服务校验，登录后自动同步云端会话。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 18),
              SegmentedButton<bool>(
                segments: const <ButtonSegment<bool>>[
                  ButtonSegment<bool>(value: false, label: Text('登录'), icon: Icon(Icons.login_rounded, size: 16)),
                  ButtonSegment<bool>(value: true, label: Text('注册'), icon: Icon(Icons.person_add_alt_rounded, size: 16)),
                ],
                selected: <bool>{_register},
                onSelectionChanged: _busy
                    ? null
                    : (Set<bool> v) {
                        setState(() {
                          _register = v.first;
                          _error = null;
                        });
                      },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _username,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '用户名',
                  hintText: '3–32 位，中英文 / 数字 / _ . -',
                  prefixIcon: Icon(Icons.alternate_email_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _password,
                enabled: !_busy,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: '密码',
                  hintText: '6–64 位',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19),
                  ),
                ),
              ),
              if (_register) ...<Widget>[
                const SizedBox(height: 10),
                TextField(
                  controller: _nickname,
                  enabled: !_busy,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: '昵称（可选）',
                    prefixIcon: Icon(Icons.badge_outlined, size: 20),
                  ),
                ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.error_outline_rounded, color: cs.error, size: 18),
                      const SizedBox(width: 7),
                      Expanded(child: Text(_error!, style: TextStyle(color: cs.error, fontSize: 12.5))),
                    ],
                  ),
                ),
              ],
              if (_progress.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 9),
                    Expanded(child: Text(_progress, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant))),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_register ? '注册并登录' : '登录'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _register = !_register),
                child: Text(_register ? '已有账号？直接登录' : '没有账号？创建一个'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.info_outline_rounded, size: 18, color: cs.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '当前 TCP 入口为 ws://103.236.99.177:24512/chatyue，账号密码只用于这台服务；服务端 Cookie 有效期 30 天。'
                  '由于是明文 WebSocket，请只在可信网络登录。',
                  style: TextStyle(fontSize: 11.5, height: 1.45, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _loggedView(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final AuthState a = _state.auth;
    final int cloudSessions = _state.sessions.where((ChatSession s) => s.isCloud).length;
    final int messages = _state.totalMessages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 8),
        GlassCard(
          strong: true,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: <Widget>[
              Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: <Color>[cs.primary, Color.lerp(cs.primary, const Color(0xFFFF7EB3), 0.5)!],
                  ),
                ),
                child: Text(a.initials,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(a.displayName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text('@${a.username} · UID ${a.userId}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 6),
                    GlassPill(text: 'Cookie 已保存 · 30 天', icon: Icons.verified_user_outlined, filled: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '云端同步',
          subtitle: '登录 / 手动同步都会拉取服务端最近 200 条会话记录',
          children: <Widget>[
            SettingTile(
              icon: Icons.cloud_done_outlined,
              title: '云端会话',
              subtitle: '$cloudSessions 个云端会话 · 本地共 $messages 条消息',
              trailing: GlassPill(text: '${_state.sessions.length}', icon: Icons.forum_outlined),
            ),
            const Divider(height: 1),
            SettingTile(
              icon: Icons.key_rounded,
              title: 'Cookie',
              subtitle: a.maskedCookie,
              trailing: const Icon(Icons.chevron_right_rounded, size: 18),
              onTap: () {
                showDialog<void>(
                  context: context,
                  builder: (BuildContext ctx) => AlertDialog(
                    title: const Text('Cookie'),
                    content: SelectableText(a.cookie),
                    actions: <Widget>[TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭'))],
                  ),
                );
              },
            ),
            const Divider(height: 1),
            SettingTile(
              icon: Icons.event_available_outlined,
              title: '有效期至',
              subtitle: '${a.expiresAt.year}-${a.expiresAt.month.toString().padLeft(2, '0')}-${a.expiresAt.day.toString().padLeft(2, '0')} '
                  '${a.expiresAt.hour.toString().padLeft(2, '0')}:${a.expiresAt.minute.toString().padLeft(2, '0')}',
            ),
            const Divider(height: 1),
            SettingTile(
              icon: Icons.sync_rounded,
              title: '立即同步',
              subtitle: '重新拉取云端会话与消息',
              trailing: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.chevron_right_rounded, size: 18),
              onTap: _busy ? null : _sync,
            ),
            if (_progress.isNotEmpty) ...<Widget>[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 8),
                    Text(_progress, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
            if (_error != null) ...<Widget>[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Text(_error!, style: TextStyle(fontSize: 12, color: cs.error)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '诊断',
          children: <Widget>[
            SettingTile(
              icon: Icons.monitor_heart_outlined,
              title: '连接诊断',
              subtitle: 'HTTP 健康检查 + WebSocket 握手',
              trailing: const Icon(Icons.chevron_right_rounded, size: 18),
              onTap: _busy ? null : _diagnostics,
            ),
            const Divider(height: 1),
            SettingTile(
              icon: Icons.phone_iphone_rounded,
              title: '当前设备',
              subtitle: '${_state.device['model'] ?? 'iPhone'} · iOS ${_state.device['systemVersion'] ?? '15.0'}'
                  ' · ${_state.device['machine'] ?? ''}',
            ),
            const Divider(height: 1),
            SettingTile(
              icon: Icons.dns_outlined,
              title: '服务器',
              subtitle: '103.236.99.177:24512 · nginx → ChatYUE TCP',
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Icon(Icons.logout_rounded, color: cs.error, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('退出后 Cookie 会被服务端注销，本地会话仍保留。',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
              TextButton(
                onPressed: _busy ? null : _logout,
                style: TextButton.styleFrom(foregroundColor: cs.error),
                child: const Text('退出登录'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
