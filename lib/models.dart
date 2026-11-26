import 'dart:convert';

import 'package:flutter/material.dart';

const List<Color> kAccents = <Color>[
  Color(0xFF6750A4),
  Color(0xFFE85D8A),
  Color(0xFF3482FF),
  Color(0xFF16A37B),
  Color(0xFFF08A24),
  Color(0xFF8E5CF7),
];

enum UiStyle { m3, miuix }

enum ChatMode { thinking, fast }

extension ChatModeX on ChatMode {
  String get wire => this == ChatMode.fast ? 'fast' : 'thinking';

  String get label => this == ChatMode.fast ? '快速' : '思考';

  String get modelName =>
      this == ChatMode.fast ? 'glm-4.7-flash' : 'GLM-4.1V-Thinking-Flash';
}

class AppSettings {
  ThemeMode themeMode;
  UiStyle uiStyle;
  int accentIndex;
  double fontScale;
  bool bingSearch;
  ChatMode defaultMode;
  bool memory;
  int contextRounds;
  String systemPrompt;
  bool liquidGlass;
  bool haptics;
  bool saveCloudImages;

  AppSettings({
    required this.themeMode,
    required this.uiStyle,
    required this.accentIndex,
    required this.fontScale,
    required this.bingSearch,
    required this.defaultMode,
    required this.memory,
    required this.contextRounds,
    required this.systemPrompt,
    required this.liquidGlass,
    required this.haptics,
    required this.saveCloudImages,
  });

  factory AppSettings.defaults() => AppSettings(
        themeMode: ThemeMode.system,
        uiStyle: UiStyle.m3,
        accentIndex: 0,
        fontScale: 1.0,
        bingSearch: true,
        defaultMode: ChatMode.thinking,
        memory: true,
        contextRounds: 10,
        systemPrompt: '',
        liquidGlass: true,
        haptics: true,
        saveCloudImages: false,
      );

  Color get accent => kAccents[accentIndex % kAccents.length];

  AppSettings copyWith({
    ThemeMode? themeMode,
    UiStyle? uiStyle,
    int? accentIndex,
    double? fontScale,
    bool? bingSearch,
    ChatMode? defaultMode,
    bool? memory,
    int? contextRounds,
    String? systemPrompt,
    bool? liquidGlass,
    bool? haptics,
    bool? saveCloudImages,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      uiStyle: uiStyle ?? this.uiStyle,
      accentIndex: accentIndex ?? this.accentIndex,
      fontScale: fontScale ?? this.fontScale,
      bingSearch: bingSearch ?? this.bingSearch,
      defaultMode: defaultMode ?? this.defaultMode,
      memory: memory ?? this.memory,
      contextRounds: contextRounds ?? this.contextRounds,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      liquidGlass: liquidGlass ?? this.liquidGlass,
      haptics: haptics ?? this.haptics,
      saveCloudImages: saveCloudImages ?? this.saveCloudImages,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'themeMode': themeMode.name,
        'uiStyle': uiStyle.name,
        'accentIndex': accentIndex,
        'fontScale': fontScale,
        'bingSearch': bingSearch,
        'defaultMode': defaultMode.name,
        'memory': memory,
        'contextRounds': contextRounds,
        'systemPrompt': systemPrompt,
        'liquidGlass': liquidGlass,
        'haptics': haptics,
        'saveCloudImages': saveCloudImages,
      };

  factory AppSettings.fromJson(Map<String, dynamic>? json) {
    final AppSettings d = AppSettings.defaults();
    if (json == null) return d;
    String pickEnum(String? v, List<String> allowed, String fallback) {
      if (v == null) return fallback;
      return allowed.contains(v) ? v : fallback;
    }

    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (ThemeMode e) => e.name == pickEnum(json['themeMode'] as String?, ThemeMode.values.map((ThemeMode e) => e.name).toList(), d.themeMode.name),
        orElse: () => d.themeMode,
      ),
      uiStyle: UiStyle.values.firstWhere(
        (UiStyle e) => e.name == pickEnum(json['uiStyle'] as String?, UiStyle.values.map((UiStyle e) => e.name).toList(), d.uiStyle.name),
        orElse: () => d.uiStyle,
      ),
      accentIndex: (json['accentIndex'] as num?)?.toInt() ?? d.accentIndex,
      fontScale: (json['fontScale'] as num?)?.toDouble() ?? d.fontScale,
      bingSearch: json['bingSearch'] as bool? ?? d.bingSearch,
      defaultMode: ChatMode.values.firstWhere(
        (ChatMode e) => e.name == pickEnum(json['defaultMode'] as String?, ChatMode.values.map((ChatMode e) => e.name).toList(), d.defaultMode.name),
        orElse: () => d.defaultMode,
      ),
      memory: json['memory'] as bool? ?? d.memory,
      contextRounds: (json['contextRounds'] as num?)?.toInt() ?? d.contextRounds,
      systemPrompt: json['systemPrompt'] as String? ?? d.systemPrompt,
      liquidGlass: json['liquidGlass'] as bool? ?? d.liquidGlass,
      haptics: json['haptics'] as bool? ?? d.haptics,
      saveCloudImages: json['saveCloudImages'] as bool? ?? d.saveCloudImages,
    );
  }
}

class AuthState {
  String cookie;
  String username;
  String nickname;
  int userId;
  int loginAt;
  int expiresIn;

  AuthState({
    required this.cookie,
    required this.username,
    required this.nickname,
    required this.userId,
    required this.loginAt,
    required this.expiresIn,
  });

  factory AuthState.empty() => AuthState(
        cookie: '',
        username: '',
        nickname: '',
        userId: 0,
        loginAt: 0,
        expiresIn: 2592000,
      );

  bool get isLoggedIn => cookie.isNotEmpty;

  String get displayName => nickname.isNotEmpty ? nickname : (username.isNotEmpty ? username : '未登录');

  String get initials {
    final String n = displayName;
    if (n.isEmpty) return 'Y';
    return n.substring(0, 1).toUpperCase();
  }

  String get maskedCookie {
    if (cookie.length <= 10) return cookie;
    return '${cookie.substring(0, 6)}…${cookie.substring(cookie.length - 4)}';
  }

  DateTime get expiresAt => DateTime.fromMillisecondsSinceEpoch(loginAt + expiresIn * 1000);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'cookie': cookie,
        'username': username,
        'nickname': nickname,
        'userId': userId,
        'loginAt': loginAt,
        'expiresIn': expiresIn,
      };

  factory AuthState.fromJson(Map<String, dynamic>? json) {
    if (json == null) return AuthState.empty();
    return AuthState(
      cookie: json['cookie'] as String? ?? '',
      username: json['username'] as String? ?? '',
      nickname: json['nickname'] as String? ?? '',
      userId: (json['userId'] as num?)?.toInt() ?? 0,
      loginAt: (json['loginAt'] as num?)?.toInt() ?? 0,
      expiresIn: (json['expiresIn'] as num?)?.toInt() ?? 2592000,
    );
  }
}

class ChatMessage {
  String id;
  String role;
  String content;
  String reasoning;
  int searchCount;
  bool streaming;
  bool stopped;
  String? error;
  int createdAt;
  List<String> attachments;

  ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.reasoning = '',
    this.searchCount = 0,
    this.streaming = false,
    this.stopped = false,
    this.error,
    required this.createdAt,
    List<String>? attachments,
  }) : attachments = attachments ?? <String>[];

  bool get isUser => role == 'user';

  bool get isEmpty => content.trim().isEmpty && reasoning.trim().isEmpty;

  factory ChatMessage.user(String text, {List<String>? attachments}) => ChatMessage(
        id: newId('m'),
        role: 'user',
        content: text,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        attachments: attachments,
      );

  factory ChatMessage.assistant({bool streaming = false}) => ChatMessage(
        id: newId('m'),
        role: 'assistant',
        content: '',
        createdAt: DateTime.now().millisecondsSinceEpoch,
        streaming: streaming,
      );

  factory ChatMessage.fromCloud(Map<String, dynamic> json) {
    final String role = json['role'] as String? ?? 'user';
    final String content = json['content'] as String? ?? '';
    final String reasoning = json['reasoning'] as String? ?? '';
    int search = 0;
    final Object? metaRaw = json['meta'];
    if (metaRaw is String && metaRaw.trim().startsWith('{')) {
      try {
        final Map<String, dynamic> meta = Map<String, dynamic>.from(jsonDecode(metaRaw) as Map);
        final Object? sr = meta['search'];
        if (sr is List) search = sr.length;
      } catch (_) {}
    }
    final Object? at = json['created_at'];
    final int ts = at is num ? at.toInt() * 1000 : DateTime.now().millisecondsSinceEpoch;
    return ChatMessage(
      id: json['id']?.toString() ?? newId('c'),
      role: role == 'assistant' ? 'assistant' : 'user',
      content: content,
      reasoning: reasoning,
      searchCount: search,
      createdAt: ts,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'role': role,
        'content': content,
        'reasoning': reasoning,
        'searchCount': searchCount,
        'createdAt': createdAt,
        'attachments': attachments,
        if (error != null) 'error': error,
        if (stopped) 'stopped': true,
      };
}

class ChatSession {
  String id;
  String? remoteId;
  String title;
  int createdAt;
  int updatedAt;
  String systemPrompt;
  List<ChatMessage> messages;

  ChatSession({
    required this.id,
    this.remoteId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.systemPrompt = '',
    List<ChatMessage>? messages,
  }) : messages = messages ?? <ChatMessage>[];

  factory ChatSession.empty() => ChatSession(
        id: newId('s'),
        title: '新对话',
        createdAt: DateTime.now().millisecondsSinceEpoch,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );

  bool get isCloud => (remoteId ?? '').isNotEmpty;

  String get displayTitle => title.trim().isEmpty ? '新对话' : title;

  String get preview {
    for (int i = messages.length - 1; i >= 0; i--) {
      final String t = messages[i].content.replaceAll('\n', ' ').trim();
      if (t.isNotEmpty) return t.length > 80 ? '${t.substring(0, 80)}…' : t;
    }
    return isCloud ? '云端会话 · 点击继续' : '还没有消息';
  }

  void autoTitle() {
    if (title.trim().isNotEmpty && title != '新对话') return;
    for (final ChatMessage m in messages) {
      if (m.isUser && m.content.trim().isNotEmpty) {
        final String t = m.content.trim().replaceAll('\n', ' ');
        title = t.length > 18 ? '${t.substring(0, 18)}…' : t;
        return;
      }
    }
  }

  factory ChatSession.fromCloud(Map<String, dynamic> conv, List<Map<String, dynamic>> messages) {
    final String rid = conv['id']?.toString() ?? '';
    final int created = (conv['created_at'] as num?)?.toInt() ?? 0;
    final int updated = (conv['updated_at'] as num?)?.toInt() ?? created;
    final List<ChatMessage> list = <ChatMessage>[];
    for (final Map<String, dynamic> m in messages) {
      final ChatMessage msg = ChatMessage.fromCloud(m);
      if (!msg.isEmpty) list.add(msg);
    }
    final ChatSession s = ChatSession(
      id: 'r_${safeId(rid)}',
      remoteId: rid,
      title: conv['title'] as String? ?? '云端会话',
      createdAt: created > 0 ? created * 1000 : DateTime.now().millisecondsSinceEpoch,
      updatedAt: updated > 0 ? updated * 1000 : DateTime.now().millisecondsSinceEpoch,
      messages: list,
    );
    if (list.isEmpty) s.title = '云端会话';
    return s;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        if (remoteId != null) 'remoteId': remoteId,
        'title': title,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'systemPrompt': systemPrompt,
        'messages': messages.map((ChatMessage e) => e.toJson()).toList(),
      };

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    return ChatSession(
      id: json['id']?.toString() ?? newId('s'),
      remoteId: json['remoteId'] as String?,
      title: json['title'] as String? ?? '新对话',
      createdAt: (json['createdAt'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      systemPrompt: json['systemPrompt'] as String? ?? '',
      messages: (json['messages'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((Map e) => ChatMessage(
                id: e['id']?.toString() ?? newId('m'),
                role: e['role']?.toString() ?? 'assistant',
                content: e['content']?.toString() ?? '',
                reasoning: e['reasoning']?.toString() ?? '',
                searchCount: (e['searchCount'] as num?)?.toInt() ?? 0,
                createdAt: (e['createdAt'] as num?)?.toInt() ?? 0,
                error: e['error']?.toString(),
                stopped: e['stopped'] == true,
                attachments: (e['attachments'] as List<dynamic>? ?? <dynamic>[])
                    .map((dynamic x) => x.toString())
                    .toList(),
              ))
          .toList(),
    );
  }
}

String newId(String prefix) {
  return '$prefix${DateTime.now().microsecondsSinceEpoch}${(DateTime.now().microsecond % 97)}';
}

String safeId(String id) {
  final StringBuffer b = StringBuffer();
  for (int i = 0; i < id.length && b.length < 48; i++) {
    final int c = id.codeUnitAt(i);
    final bool ok = (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 45 || c == 95;
    b.write(ok ? id[i] : '_');
  }
  return b.isEmpty ? 'cloud' : b.toString();
}
