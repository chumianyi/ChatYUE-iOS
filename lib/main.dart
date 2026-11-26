import 'dart:ui';

import 'package:flutter/material.dart';

import 'app.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('ChatYUE uncaught: $error\n$stack');
    return true;
  };

  final AppState state = await AppState.bootstrap();
  await NativeBridge.setGlassBackground(state.liquidGlassAvailable && state.settings.liquidGlass);
  runApp(ChatYueApp(state: state));
}
