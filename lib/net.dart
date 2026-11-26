import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'store.dart';

class TcpException implements Exception {
  final String message;
  TcpException(this.message);
  @override
  String toString() => message;
}

class AuthEvent {
  final AuthState? auth;
  final ChatSession? conversation;
  final int conversations;
  final int messages;
  final bool done;

  const AuthEvent({
    this.auth,
    this.conversation,
    this.conversations = 0,
    this.messages = 0,
    this.done = false,
  });
}

class ChatEvent {
  final String type;
  final String text;
  final String reasoning;
  final int searchCount;
  final String? conversationId;
  final String? title;
  final String? error;
  final bool replace;

  const ChatEvent(
    this.type, {
    this.text = '',
    this.reasoning = '',
    this.searchCount = 0,
    this.conversationId,
    this.title,
    this.error,
    this.replace = false,
  });
}

class ChatHandle {
  final Stream<ChatEvent> events;
  final void Function() cancel;
  ChatHandle(this.events, this.cancel);
  void close() => cancel();
}

class HealthResult {
  final bool ok;
  final String message;
  final int costMs;
  const HealthResult(this.ok, this.message, this.costMs);
}

class TcpClient {
  static const String host = '103.236.99.177';
  static const int port = 24512;
  static const String path = '/chatyue';
  static const String healthUrl = 'http://$host:$port$path/health';

  static String _id() => 'c${DateTime.now().microsecondsSinceEpoch}';

  static Map<String, dynamic> _env(String type, Map<String, dynamic> data) {
    return <String, dynamic>{'v': 1, 'id': _id(), 'type': type, 'data': data};
  }

  static Future<WebSocket> _connect({int timeoutSeconds = 20}) async {
    final String ua = await NativeBridge.userAgent();
    final WebSocket ws = await WebSocket.connect(
      'ws://$host:$port$path',
      headers: <String, dynamic>{'User-Agent': ua},
    ).timeout(Duration(seconds: timeoutSeconds));
    ws.pingInterval = const Duration(seconds: 30);
    return ws;
  }

  static String _rawText(dynamic raw) {
    if (raw is String) return raw;
    if (raw is List<int>) return utf8.decode(raw);
    return raw.toString();
  }

  static String _humanize(String msg) {
    if (msg.contains('1305') || msg.contains('429')) {
      return '模型当前访问量过大，请稍后重试';
    }
    if (msg.contains('401')) return '登录已失效，请重新登录';
    if (msg.contains('too_large')) return '消息过大，单帧上限 1 MB';
    return msg;
  }

  static Stream<AuthEvent> authenticate({
    bool register = false,
    String username = '',
    String password = '',
    String nickname = '',
    String cookie = '',
  }) async* {
    final WebSocket ws = await _connect();
    int conversations = 0;
    int messages = 0;
    bool authed = false;
    try {
      final Map<String, dynamic> data = <String, dynamic>{};
      if (cookie.isNotEmpty) {
        data['cookie'] = cookie;
      } else {
        data['username'] = username;
        data['password'] = password;
        if (register && nickname.trim().isNotEmpty) data['nickname'] = nickname.trim();
      }
      final String type = cookie.isNotEmpty ? 'resume' : (register ? 'register' : 'login');
      ws.add(jsonEncode(_env(type, data)));

      await for (final dynamic raw in ws) {
        final Object? decoded = jsonDecode(_rawText(raw));
        if (decoded is! Map) continue;
        final Map<String, dynamic> o = Map<String, dynamic>.from(decoded);
        final String t = o['type']?.toString() ?? '';
        final Map<String, dynamic> d =
            o['data'] is Map ? Map<String, dynamic>.from(o['data'] as Map) : <String, dynamic>{};

        if (t == 'auth.ok') {
          authed = true;
          final Map<String, dynamic> user =
              d['user'] is Map ? Map<String, dynamic>.from(d['user'] as Map) : <String, dynamic>{};
          final AuthState state = AuthState(
            cookie: d['cookie']?.toString() ?? '',
            username: user['username']?.toString() ?? username,
            nickname: user['nickname']?.toString() ?? nickname,
            userId: (user['id'] as num?)?.toInt() ?? 0,
            loginAt: DateTime.now().millisecondsSinceEpoch,
            expiresIn: (d['expires_in'] as num?)?.toInt() ?? 2592000,
          );
          yield AuthEvent(auth: state, conversations: conversations, messages: messages);
        } else if (t == 'sync.conversation') {
          final Object? convRaw = d['conversation'];
          if (convRaw is Map) {
            final Map<String, dynamic> conv = Map<String, dynamic>.from(convRaw);
            final List<Map<String, dynamic>> list = <Map<String, dynamic>>[];
            final Object? msgs = d['messages'];
            if (msgs is List) {
              for (final Object? m in msgs) {
                if (m is Map) list.add(Map<String, dynamic>.from(m));
              }
            }
            conversations++;
            messages += list.length;
            final ChatSession session = ChatSession.fromCloud(conv, list);
            yield AuthEvent(
              conversation: session,
              conversations: conversations,
              messages: messages,
            );
          }
        } else if (t == 'sync.done') {
          yield AuthEvent(
            conversations: (d['conversations'] as num?)?.toInt() ?? conversations,
            messages: (d['messages'] as num?)?.toInt() ?? messages,
            done: true,
          );
          return;
        } else if (t == 'error') {
          throw TcpException(_humanize(d['message']?.toString() ?? '请求失败'));
        }
      }
      if (!authed) throw TcpException('连接已断开，未完成登录');
      throw TcpException('同步未完成，连接已断开');
    } on TimeoutException {
      throw TcpException('连接超时，请检查网络后重试');
    } on SocketException catch (e) {
      throw TcpException('网络不可用：${e.message}');
    } finally {
      await ws.close();
    }
  }

  static Future<void> logout(String cookie) async {
    if (cookie.isEmpty) return;
    WebSocket? ws;
    try {
      ws = await _connect(timeoutSeconds: 12);
      ws.add(jsonEncode(_env('logout', <String, dynamic>{'cookie': cookie})));
      await ws.first.timeout(const Duration(seconds: 12));
    } catch (_) {
      // 服务端不可达也允许本地退出。
    } finally {
      await ws?.close();
    }
  }

  static Future<void> conversationCommand(
    String cookie,
    String conversationId,
    String type, {
    String title = '',
  }) async {
    if (cookie.isEmpty || conversationId.isEmpty) return;
    WebSocket? ws;
    try {
      ws = await _connect(timeoutSeconds: 12);
      ws.add(jsonEncode(_env(type, <String, dynamic>{
        'cookie': cookie,
        'conversation_id': conversationId,
        if (title.isNotEmpty) 'title': title,
      })));
      final dynamic raw = await ws.first.timeout(const Duration(seconds: 12));
      final Object? decoded = jsonDecode(_rawText(raw));
      if (decoded is Map && decoded['type'] == 'error') {
        final Object? d = decoded['data'];
        final String msg = d is Map ? (d['message']?.toString() ?? '操作失败') : '操作失败';
        throw TcpException(_humanize(msg));
      }
    } finally {
      await ws?.close();
    }
  }

  static Future<ChatHandle> chat({
    required String cookie,
    required String content,
    required ChatMode mode,
    required bool search,
    String? conversationId,
    String systemPrompt = '',
    List<String> attachments = const <String>[],
    bool regenerate = false,
  }) async {
    if (cookie.isEmpty) throw TcpException('请先登录 ChatYUE 账号');
    if (content.trim().isEmpty) throw TcpException('图片不会上传到服务器，请用文字描述图片内容');

    final WebSocket ws = await _connect(timeoutSeconds: 20);
    final StreamController<ChatEvent> controller = StreamController<ChatEvent>();
    late StreamSubscription<dynamic> sub;
    bool closed = false;
    final StringBuffer acc = StringBuffer();

    Future<void> finish() async {
      if (closed) return;
      closed = true;
      await sub.cancel();
      await ws.close();
      if (!controller.isClosed) await controller.close();
    }

    final Map<String, dynamic> data = <String, dynamic>{
      'cookie': cookie,
      'content': content,
      'mode': mode.wire,
      'search': search,
      if (conversationId != null && conversationId.isNotEmpty) 'conversation_id': conversationId,
      if (regenerate) 'regen': true,
      if (systemPrompt.trim().isNotEmpty)
        'system': systemPrompt.trim().length > 4000
            ? systemPrompt.trim().substring(0, 4000)
            : systemPrompt.trim(),
      if (attachments.isNotEmpty)
        'attachments': attachments
            .map((String n) => <String, dynamic>{
                  'type': _isImage(n) ? 'image' : 'file',
                  'name': n.split('/').last,
                })
            .toList(),
    };
    ws.add(jsonEncode(_env('chat', data)));

    sub = ws.listen(
      (dynamic raw) {
        try {
          final Object? decoded = jsonDecode(_rawText(raw));
          if (decoded is! Map) return;
          final Map<String, dynamic> o = Map<String, dynamic>.from(decoded);
          final String t = o['type']?.toString() ?? '';
          final Map<String, dynamic> d =
              o['data'] is Map ? Map<String, dynamic>.from(o['data'] as Map) : <String, dynamic>{};

          if (t == 'chat.search') {
            final Object? results = d['results'];
            controller.add(ChatEvent('search',
                searchCount: results is List ? results.length : 0,
                error: d['error']?.toString()));
          } else if (t == 'chat.start') {
            controller.add(ChatEvent('start', conversationId: d['conversation_id']?.toString()));
          } else if (t == 'chat.reasoning') {
            controller.add(ChatEvent('reasoning', reasoning: d['content']?.toString() ?? ''));
          } else if (t == 'chat.delta') {
            final String piece = d['content']?.toString() ?? '';
            acc.write(piece);
            controller.add(ChatEvent('delta', text: piece));
          } else if (t == 'chat.done') {
            final String full = d['content']?.toString() ?? '';
            controller.add(ChatEvent(
              'done',
              text: full,
              reasoning: d['reasoning']?.toString() ?? '',
              conversationId: d['conversation_id']?.toString(),
              title: d['title']?.toString(),
              replace: acc.isEmpty && full.isNotEmpty,
            ));
            unawaited(finish());
          } else if (t == 'chat.error') {
            controller.add(ChatEvent('error', error: _humanize(d['message']?.toString() ?? '模型调用失败')));
            unawaited(finish());
          } else if (t == 'error') {
            controller.add(ChatEvent('error', error: _humanize(d['message']?.toString() ?? '请求失败')));
            unawaited(finish());
          }
        } catch (e) {
          controller.add(ChatEvent('error', error: '解析响应失败：$e'));
          unawaited(finish());
        }
      },
      onError: (Object e) {
        controller.add(ChatEvent('error', error: '连接中断：$e'));
        unawaited(finish());
      },
      onDone: () {
        if (closed) return;
        closed = true;
        if (!controller.isClosed) {
          controller.add(const ChatEvent('closed'));
          controller.close();
        }
      },
      cancelOnError: true,
    );

    return ChatHandle(controller.stream, () {
      unawaited(finish());
    });
  }

  static bool _isImage(String path) {
    final String p = path.toLowerCase();
    return p.endsWith('.jpg') || p.endsWith('.jpeg') || p.endsWith('.png') || p.endsWith('.webp') ||
        p.endsWith('.gif') || p.endsWith('.bmp') || p.endsWith('.heic');
  }

  static Future<HealthResult> health() async {
    final Stopwatch sw = Stopwatch()..start();
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 7);
      final HttpClientRequest req = await client.getUrl(Uri.parse(healthUrl));
      req.headers.set('User-Agent', await NativeBridge.userAgent());
      final HttpClientResponse res = await req.close().timeout(const Duration(seconds: 8));
      final String body = await utf8.decoder.bind(res).join().timeout(const Duration(seconds: 8));
      final bool ok = res.statusCode == 200 && body.contains('"ok":true');
      sw.stop();
      return HealthResult(ok, ok ? '服务正常（HTTP 200）' : 'HTTP ${res.statusCode}', sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      return HealthResult(false, '连接失败：$e', sw.elapsedMilliseconds);
    } finally {
      client?.close(force: true);
    }
  }

  static Future<HealthResult> probe() async {
    final Stopwatch sw = Stopwatch()..start();
    WebSocket? ws;
    try {
      ws = await _connect(timeoutSeconds: 8);
      ws.add(jsonEncode(_env('ping', <String, dynamic>{})));
      final dynamic raw = await ws.first.timeout(const Duration(seconds: 8));
      final Object? decoded = jsonDecode(_rawText(raw));
      final String type = decoded is Map ? (decoded['type']?.toString() ?? '') : '';
      sw.stop();
      if (type == 'pong' || type == 'ping.ok') return HealthResult(true, 'WebSocket 正常（$type）', sw.elapsedMilliseconds);
      return HealthResult(false, '握手成功，但返回 $type', sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      return HealthResult(false, 'WebSocket 失败：$e', sw.elapsedMilliseconds);
    } finally {
      await ws?.close();
    }
  }
}
