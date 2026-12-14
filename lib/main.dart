import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/router.dart';
import 'core/theme.dart';
import 'core/timer_notification.dart';
import 'viewmodels/timer_viewmodel.dart';

const _siriChannel = MethodChannel('com.lehrerzeit/siri');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');
  await initTimerNotifications();
  runApp(const ProviderScope(child: TimeTrackingApp()));
}

class TimeTrackingApp extends ConsumerStatefulWidget {
  const TimeTrackingApp({super.key});

  @override
  ConsumerState<TimeTrackingApp> createState() => _TimeTrackingAppState();
}

class _TimeTrackingAppState extends ConsumerState<TimeTrackingApp> {
  @override
  void initState() {
    super.initState();

    onNotificationAction = (actionId) {
      if (actionId == 'stop') {
        ref.read(timerProvider.notifier).stop();
      }
      // 'switch' opens the app to foreground; user taps category on start screen.
    };

    _siriChannel.setMethodCallHandler(_handleSiriCall);
  }

  Future<void> _handleSiriCall(MethodCall call) async {
    // Navigate to start tab first so the user sees the timer state.
    router.go('/start');

    switch (call.method) {
      case 'start':
        // Just open the start screen — user picks the category there.
        // (Free-text String parameters are not allowed in App Shortcuts.)
        break;
      case 'stop':
        await ref.read(timerProvider.notifier).stop();
    }

  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Time Tracking',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    );
  }
}
