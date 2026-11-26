import 'package:flutter/material.dart';

import 'account_page.dart';
import 'about_page.dart';
import 'models.dart';
import 'store.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  final bool embedded;
  const SettingsPage({super.key, this.embedded = true});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late AppState _state;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _state = AppScope.of(context);
  }

  void _update(AppSettings next) {
    _state.setSettings(next);
    setState(() {});
  }

  Future<void> _editSystemPrompt() async {
    final TextEditingController c = TextEditingController(text: _state.settings.systemPrompt);
    final String? v = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('全局系统提示词'),
        content: TextField(
          controller: c,
          autofocus: true,
          minLines: 5,
          maxLines: 10,
          maxLength: 4000,
          decoration: const InputDecoration(
            hintText: '例如：你是一名严谨、直接的中文助手，先给结论再解释。',
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('保存')),
        ],
      ),
    );
    c.dispose();
    if (v == null) return;
    _update(_state.settings.copyWith(systemPrompt: v));
    showToast(context, '全局系统提示词已保存');
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final AppSettings s = _state.settings;
    final bool glass = _state.liquidGlassAvailable;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: <Widget>[
          PageHeader(
            title: '设置',
            subtitle: '外观 · 对话 · 账号 · 关于',
            leading: widget.embedded
                ? null
                : IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  ),
          ),
          Expanded(
            child: PageBody(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: <Widget>[
                  SectionCard(
                    title: '外观',
                    subtitle: '默认 M3；可切换 Miuix（HyperOS 风格）',
                    children: <Widget>[
                      SettingTile(
                        icon: Icons.dashboard_customize_outlined,
                        title: '界面风格',
                        subtitle: s.uiStyle == UiStyle.m3 ? 'Material 3' : 'Miuix · 大圆角 / 胶囊',
                        trailing: SegmentedButton<UiStyle>(
                          segments: const <ButtonSegment<UiStyle>>[
                            ButtonSegment<UiStyle>(value: UiStyle.m3, label: Text('M3')),
                            ButtonSegment<UiStyle>(value: UiStyle.miuix, label: Text('Miuix')),
                          ],
                          selected: <UiStyle>{s.uiStyle},
                          showSelectedIcon: false,
                          onSelectionChanged: (Set<UiStyle> v) => _update(s.copyWith(uiStyle: v.first)),
                        ),
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.brightness_6_outlined,
                        title: '主题模式',
                        subtitle: s.themeMode == ThemeMode.system
                            ? '跟随系统'
                            : s.themeMode == ThemeMode.light
                                ? '浅色'
                                : '深色',
                        trailing: SegmentedButton<ThemeMode>(
                          segments: const <ButtonSegment<ThemeMode>>[
                            ButtonSegment<ThemeMode>(value: ThemeMode.system, label: Text('自动')),
                            ButtonSegment<ThemeMode>(value: ThemeMode.light, label: Text('浅色')),
                            ButtonSegment<ThemeMode>(value: ThemeMode.dark, label: Text('深色')),
                          ],
                          selected: <ThemeMode>{s.themeMode},
                          showSelectedIcon: false,
                          onSelectionChanged: (Set<ThemeMode> v) => _update(s.copyWith(themeMode: v.first)),
                        ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Icon(Icons.palette_outlined, size: 18),
                                const SizedBox(width: 8),
                                const Text('强调色', style: TextStyle(fontWeight: FontWeight.w600)),
                                const Spacer(),
                                Text(s.accent.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase(),
                                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 12,
                              runSpacing: 10,
                              children: <Widget>[
                                for (int i = 0; i < kAccents.length; i++)
                                  GestureDetector(
                                    onTap: () => _update(s.copyWith(accentIndex: i)),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 160),
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: kAccents[i],
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: s.accentIndex == i ? cs.onSurface : Colors.transparent,
                                          width: 2,
                                        ),
                                        boxShadow: <BoxShadow>[
                                          BoxShadow(color: kAccents[i].withValues(alpha: 0.28), blurRadius: 10),
                                        ],
                                      ),
                                      child: s.accentIndex == i
                                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                                          : null,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.format_size_rounded, size: 18),
                            const SizedBox(width: 8),
                            const Text('字号', style: TextStyle(fontWeight: FontWeight.w600)),
                            Expanded(
                              child: Slider(
                                value: s.fontScale,
                                min: 0.85,
                                max: 1.30,
                                divisions: 9,
                                label: '${(s.fontScale * 100).round()}%',
                                onChanged: (double v) => _update(s.copyWith(fontScale: v)),
                              ),
                            ),
                            SizedBox(
                              width: 46,
                              child: Text('${(s.fontScale * 100).round()}%',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: '液态玻璃',
                    subtitle: glass ? '当前系统支持 iOS 26 Liquid Glass' : '当前系统低于 iOS 26，使用毛玻璃回退',
                    children: <Widget>[
                      SwitchTile(
                        icon: Icons.water_drop_outlined,
                        title: '液态玻璃效果',
                        subtitle: glass
                            ? '原生 UIGlassEffect + Flutter 折射高光'
                            : 'iOS 15–25 使用 UIBlurEffect 毛玻璃',
                        value: s.liquidGlass && glass,
                        onChanged: glass ? (bool v) => _update(s.copyWith(liquidGlass: v)) : (_) {},
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.phone_iphone_rounded,
                        title: '设备',
                        subtitle: '${_state.device['model'] ?? 'iPhone'} · iOS ${_state.device['systemVersion'] ?? '15.0'}',
                        trailing: GlassPill(
                          text: glass ? 'iOS 26+' : '毛玻璃',
                          icon: glass ? Icons.water_drop_rounded : Icons.blur_on_rounded,
                          filled: glass,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: '对话',
                    children: <Widget>[
                      SettingTile(
                        icon: Icons.auto_awesome_rounded,
                        title: '默认模式',
                        subtitle: '思考：GLM-4.1V-Thinking；快速：glm-4.7-flash',
                        trailing: SegmentedButton<ChatMode>(
                          segments: const <ButtonSegment<ChatMode>>[
                            ButtonSegment<ChatMode>(value: ChatMode.thinking, label: Text('思考')),
                            ButtonSegment<ChatMode>(value: ChatMode.fast, label: Text('快速')),
                          ],
                          selected: <ChatMode>{s.defaultMode},
                          showSelectedIcon: false,
                          onSelectionChanged: (Set<ChatMode> v) => _update(s.copyWith(defaultMode: v.first)),
                        ),
                      ),
                      const Divider(height: 1),
                      SwitchTile(
                        icon: Icons.travel_explore_rounded,
                        title: '默认开启 Bing 搜索',
                        subtitle: '只在 Bing 检索，结果作为资料交给模型',
                        value: s.bingSearch,
                        onChanged: (bool v) => _update(s.copyWith(bingSearch: v)),
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.psychology_alt_outlined,
                        title: '全局系统提示词',
                        subtitle: s.systemPrompt.isEmpty ? '未设置，使用服务端默认' : '${s.systemPrompt.length} 字',
                        trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                        onTap: _editSystemPrompt,
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.cloud_outlined,
                        title: 'TCP 通道',
                        subtitle: 'ws://103.236.99.177:24512/chatyue',
                        trailing: const GlassPill(text: '内置', icon: Icons.lock_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: '账号',
                    children: <Widget>[
                      SettingTile(
                        icon: Icons.person_outline_rounded,
                        title: _state.auth.isLoggedIn ? _state.auth.displayName : '未登录',
                        subtitle: _state.auth.isLoggedIn
                            ? '@${_state.auth.username} · Cookie 30 天'
                            : '登录后同步云端会话',
                        trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const AccountPage(embedded: false)),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: '关于',
                    children: <Widget>[
                      SettingTile(
                        icon: Icons.info_outline_rounded,
                        title: 'ChatYUE 3.1',
                        subtitle: 'iOS 15+ · Dart / Flutter · M3 / Miuix',
                        trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const AboutPage()),
                          );
                        },
                      ),
                    ],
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
