import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'models.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('chatyue/native');
  static String? _cachedUA;

  static Future<String> appDir() async {
    try {
      final String? path = await _channel.invokeMethod<String>('appDir');
      if (path != null && path.isNotEmpty) return path;
    } catch (_) {}
    final Directory fallback = Directory('${Directory.systemTemp.path}/chatyue_ios');
    await fallback.create(recursive: true);
    return fallback.path;
  }

  static Future<Map<String, dynamic>> deviceInfo() async {
    try {
      final Map? raw = await _channel.invokeMapMethod<String, dynamic>('deviceInfo');
      if (raw != null) return Map<String, dynamic>.from(raw);
    } catch (_) {}
    return <String, dynamic>{
      'model': 'iPhone',
      'machine': 'iPhone',
      'systemVersion': '15.0',
      'name': 'iOS',
    };
  }

  static Future<bool> liquidGlassAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('liquidGlassAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> pickImage() async {
    try {
      return await _channel.invokeMethod<String>('pickImage');
    } catch (_) {
      return null;
    }
  }

  static Future<void> openUrl(String url) async {
    try {
      await _channel.invokeMethod<void>('openUrl', <String, dynamic>{'url': url});
    } catch (_) {}
  }

  static Future<void> setGlassBackground(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setGlassBackground', <String, dynamic>{'enabled': enabled});
    } catch (_) {}
  }

  static Future<void> haptic([String style = 'light']) async {
    try {
      await _channel.invokeMethod<void>('haptic', <String, dynamic>{'style': style});
    } catch (_) {}
  }

  static Future<String> userAgent() async {
    if (_cachedUA != null) return _cachedUA!;
    final Map<String, dynamic> d = await deviceInfo();
    final String machine = (d['machine'] ?? d['model'] ?? 'iPhone').toString();
    final String version = (d['systemVersion'] ?? '15.0').toString();
    _cachedUA = 'ChatYUE-iOS/3.1 (iOS $version; $machine)';
    return _cachedUA!;
  }
}

class LocalStore {
  final String dir;
  LocalStore(this.dir);

  Future<void> init() async {
    final Directory d = Directory(dir);
    if (!await d.exists()) await d.create(recursive: true);
  }

  File _file(String name) => File('$dir/$name.json');

  Future<Map<String, dynamic>?> read(String name) async {
    try {
      final File f = _file(name);
      if (!await f.exists()) return null;
      final String text = await f.readAsString();
      if (text.trim().isEmpty) return null;
      final Object? decoded = jsonDecode(text);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  Future<void> write(String name, Object value) async {
    try {
      final File f = _file(name);
      final File tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(value), flush: true);
      if (await f.exists()) await f.delete();
      await tmp.rename(f.path);
    } catch (_) {}
  }

  Future<void> remove(String name) async {
    try {
      final File f = _file(name);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

class AppState extends ChangeNotifier {
  AppSettings settings = AppSettings.defaults();
  AuthState auth = AuthState.empty();
  final List<ChatSession> sessions = <ChatSession>[];
  Map<String, dynamic> device = <String, dynamic>{};
  bool liquidGlassAvailable = false;
  bool ready = false;

  LocalStore? _store;
  Timer? _saveTimer;
  bool _saving = false;

  static Future<AppState> bootstrap() async {
    final AppState state = AppState();
    final String dir = await NativeBridge.appDir();
    final LocalStore store = LocalStore(dir);
    await store.init();
    state._store = store;

    final Map<String, dynamic>? settingsJson = await store.read('settings');
    final Map<String, dynamic>? authJson = await store.read('auth');
    final Map<String, dynamic>? sessionsJson = await store.read('sessions');

    state.settings = AppSettings.fromJson(settingsJson);
    state.auth = AuthState.fromJson(authJson);
    if (sessionsJson != null && sessionsJson['items'] is List) {
      for (final Object? item in sessionsJson['items'] as List<dynamic>) {
        if (item is Map) {
          try {
            state.sessions.add(ChatSession.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {}
        }
      }
    }
    state.sessions.sort((ChatSession a, ChatSession b) => b.updatedAt.compareTo(a.updatedAt));
    state.device = await NativeBridge.deviceInfo();
    state.liquidGlassAvailable = await NativeBridge.liquidGlassAvailable();
    state.ready = true;
    return state;
  }

  void setSettings(AppSettings next) {
    settings = next;
    notifyListeners();
    _store?.write('settings', settings.toJson());
    NativeBridge.setGlassBackground(next.liquidGlass && liquidGlassAvailable);
  }

  void setAuth(AuthState next) {
    auth = next;
    notifyListeners();
    _store?.write('auth', next.toJson());
  }

  void clearAuth() {
    auth = AuthState.empty();
    notifyListeners();
    _store?.remove('auth');
  }

  void addSession(ChatSession session) {
    sessions.removeWhere((ChatSession s) => s.id == session.id);
    sessions.insert(0, session);
    notifyListeners();
    scheduleSave();
  }

  void deleteSession(String id) {
    sessions.removeWhere((ChatSession s) => s.id == id);
    notifyListeners();
    scheduleSave();
  }

  ChatSession? byId(String id) {
    for (final ChatSession s in sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  ChatSession newChat() {
    final ChatSession s = ChatSession.empty();
    addSession(s);
    return s;
  }

  void touch(ChatSession session) {
    session.updatedAt = DateTime.now().millisecondsSinceEpoch;
    sessions.sort((ChatSession a, ChatSession b) => b.updatedAt.compareTo(a.updatedAt));
    notifyListeners();
    scheduleSave();
  }

  void applyCloud(ChatSession cloud) {
    ChatSession? target;
    for (final ChatSession s in sessions) {
      if (cloud.remoteId != null && s.remoteId == cloud.remoteId) {
        target = s;
        break;
      }
    }
    if (target == null) {
      target = cloud;
      sessions.insert(0, target);
    } else {
      target.remoteId = cloud.remoteId;
      target.title = cloud.title;
      target.createdAt = cloud.createdAt;
      target.updatedAt = cloud.updatedAt;
      target.messages.clear();
      target.messages.addAll(cloud.messages);
      if (target.messages.isEmpty) target.title = '云端会话';
    }
    sessions.sort((ChatSession a, ChatSession b) => b.updatedAt.compareTo(a.updatedAt));
    notifyListeners();
    scheduleSave();
  }

  void scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 280), () {
      unawaited(saveNow());
    });
  }

  Future<void> saveNow() async {
    if (_saving) return;
    _saving = true;
    try {
      await _store?.write('settings', settings.toJson());
      await _store?.write('auth', auth.toJson());
      await _store?.write('sessions', <String, dynamic>{
        'items': sessions.map((ChatSession s) => s.toJson()).toList(),
      });
    } finally {
      _saving = false;
    }
  }

  int get totalMessages => sessions.fold<int>(0, (int sum, ChatSession s) => sum + s.messages.length);
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing');
    return scope!.notifier!;
  }
}
