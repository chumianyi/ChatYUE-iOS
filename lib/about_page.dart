import 'package:flutter/material.dart';

import 'models.dart';
import 'store.dart';
import 'widgets.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: <Widget>[
          PageHeader(
            title: '关于',
            subtitle: 'ChatYUE 3.1 · iOS',
            leading: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            ),
          ),
          Expanded(
            child: PageBody(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: <Widget>[
                  GlassCard(
                    strong: true,
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      children: <Widget>[
                        const LogoMark(size: 72),
                        const SizedBox(height: 14),
                        Text('ChatYUE',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('3.1 · iOS 15+',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            const GlassPill(text: 'Dart / Flutter', icon: Icons.flutter_dash_rounded, filled: true),
                            GlassPill(
                              text: state.liquidGlassAvailable ? 'iOS 26 液态玻璃' : '毛玻璃回退',
                              icon: Icons.water_drop_outlined,
                            ),
                            GlassPill(text: state.settings.uiStyle == UiStyle.m3 ? 'M3' : 'M3 / Miuix',
                                icon: Icons.palette_outlined),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: '连接',
                    children: <Widget>[
                      SettingTile(
                        icon: Icons.dns_outlined,
                        title: 'ChatYUE TCP',
                        subtitle: '103.236.99.177:24512/chatyue',
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.health_and_safety_outlined,
                        title: '健康检查',
                        subtitle: 'http://103.236.99.177:24512/chatyue/health',
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.description_outlined,
                        title: 'TCP 协议',
                        subtitle: 'v1 信封 · register/login/resume/chat/ping',
                        trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                        onTap: () => NativeBridge.openUrl('https://github.com/chumianyi/ChatYUE-iOS/blob/main/docs/TCP-PROTOCOL.md'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: '开源与致谢',
                    children: <Widget>[
                      SettingTile(
                        icon: Icons.code_rounded,
                        title: 'ChatYUE-iOS 源码',
                        subtitle: 'github.com/chumianyi/ChatYUE-iOS',
                        trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                        onTap: () => NativeBridge.openUrl('https://github.com/chumianyi/ChatYUE-iOS'),
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.flutter_dash_rounded,
                        title: 'Flutter / Dart',
                        subtitle: 'BSD 3-Clause · flutter.dev',
                        trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                        onTap: () => NativeBridge.openUrl('https://flutter.dev'),
                      ),
                      const Divider(height: 1),
                      SettingTile(
                        icon: Icons.phone_iphone_rounded,
                        title: '当前设备',
                        subtitle: '${state.device['model'] ?? 'iPhone'} · iOS ${state.device['systemVersion'] ?? '15.0'}'
                            ' · ${state.device['machine'] ?? ''}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '© 2026 ChatYUE · 本应用不保存图片内容；TCP 通道只回显附件数量。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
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

