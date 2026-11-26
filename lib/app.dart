import 'package:flutter/material.dart';

import 'account_page.dart';
import 'home_page.dart';
import 'settings_page.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

class ChatYueApp extends StatelessWidget {
  final AppState state;
  const ChatYueApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (BuildContext context, Widget? _) {
          return MaterialApp(
            title: 'ChatYUE',
            debugShowCheckedModeBanner: false,
            themeMode: state.settings.themeMode,
            theme: buildChatTheme(state.settings, Brightness.light),
            darkTheme: buildChatTheme(state.settings, Brightness.dark),
            themeAnimationDuration: const Duration(milliseconds: 220),
            builder: (BuildContext context, Widget? child) {
              final MediaQueryData mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(state.settings.fontScale)),
                child: AppBackground(child: child ?? const SizedBox.shrink()),
              );
            },
            home: const RootShell(),
          );
        },
      ),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomePage(onOpenAccount: () => setState(() => _index = 1)),
          AccountPage(embedded: true),
          SettingsPage(embedded: true),
        ],
      ),
      bottomNavigationBar: _GlassNav(
        index: _index,
        onChanged: (int i) => setState(() => _index = i),
      ),
    );
  }
}

class _GlassNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const _GlassNav({required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final List<(IconData, IconData, String)> items = <(IconData, IconData, String)>[
      (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, '对话'),
      (Icons.person_outline_rounded, Icons.person_rounded, '账号'),
      (Icons.tune_rounded, Icons.tune_rounded, '设置'),
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
        child: GlassCard(
          radius: 26,
          strong: true,
          padding: const EdgeInsets.all(6),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => onChanged(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: index == i ? cs.primary.withValues(alpha: 0.14) : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            index == i ? items[i].$2 : items[i].$1,
                            size: 23,
                            color: index == i ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].$3,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: index == i ? FontWeight.w700 : FontWeight.w500,
                              color: index == i ? cs.primary : cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
