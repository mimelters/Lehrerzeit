import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const _notificationId = 1;
const _channelId = 'timer_running';
const _stopActionId = 'stop';
const _switchActionId = 'switch';

/// Drawable in android/app/src/main/res/drawable, protected from resource
/// shrinking by res/raw/keep.xml.
const _androidIcon = 'ic_stat_timer';

final _plugin = FlutterLocalNotificationsPlugin();
const _liveActivityChannel = MethodChannel('com.lehrerzeit/live_activity');

/// Called when the user taps Stop or Switch in the lock-screen notification.
void Function(String actionId)? onNotificationAction;

/// Never throws: the app must start even if notifications are unavailable.
Future<void> initTimerNotifications() async {
  try {
    await _initPlugin();
  } catch (e) {
    debugPrint('Notification setup failed: $e');
  }
}

Future<void> _initPlugin() async {
  final ios = DarwinInitializationSettings(
    requestAlertPermission: true,
    requestBadgePermission: false,
    requestSoundPermission: false,
    notificationCategories: [
      DarwinNotificationCategory(
        _channelId,
        actions: [
          DarwinNotificationAction.plain(
            _stopActionId,
            'Stopp',
            options: {DarwinNotificationActionOption.destructive},
          ),
          DarwinNotificationAction.plain(
            _switchActionId,
            'Wechseln',
            options: {DarwinNotificationActionOption.foreground},
          ),
        ],
        options: {DarwinNotificationCategoryOption.hiddenPreviewShowTitle},
      ),
    ],
  );

  await _plugin.initialize(
    settings: InitializationSettings(
      android: const AndroidInitializationSettings(_androidIcon),
      iOS: ios,
    ),
    onDidReceiveNotificationResponse: (response) {
      final action = response.actionId;
      if (action != null) onNotificationAction?.call(action);
    },
    onDidReceiveBackgroundNotificationResponse: _backgroundHandler,
  );

  await _plugin
      .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(alert: true, badge: false, sound: false);

  // Not awaited: the first frame must not wait for the permission dialog.
  unawaited(_requestAndroidPermission());
}

Future<void> _requestAndroidPermission() async {
  try {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  } catch (e) {
    debugPrint('Notification permission request failed: $e');
  }
}

@pragma('vm:entry-point')
void _backgroundHandler(NotificationResponse response) {
  final action = response.actionId;
  if (action != null) onNotificationAction?.call(action);
}

Future<void> startLiveActivity({
  required String categoryName,
  required DateTime startTime,
}) async {
  try {
    await _liveActivityChannel.invokeMethod('start', {
      'categoryName': categoryName,
      'startTimeMs': startTime.millisecondsSinceEpoch.toDouble(),
    });
  } catch (_) {
    // Live Activities not supported on this device/OS version — silent fail
  }
}

Future<void> stopLiveActivity() async {
  try {
    await _liveActivityChannel.invokeMethod('stop');
  } catch (_) {}
}

Future<void> showTimerNotification({
  required String categoryName,
  required Duration elapsed,
}) async {
  final h = elapsed.inHours.toString().padLeft(2, '0');
  final m = (elapsed.inMinutes % 60).toString().padLeft(2, '0');
  final s = (elapsed.inSeconds % 60).toString().padLeft(2, '0');

  const android = AndroidNotificationDetails(
    _channelId,
    'Laufender Timer',
    channelDescription: 'Zeigt die aktuell laufende Tätigkeit an',
    importance: Importance.low,
    priority: Priority.low,
    ongoing: true,
    autoCancel: false,
    onlyAlertOnce: true,
    showWhen: false,
  );

  const ios = DarwinNotificationDetails(
    categoryIdentifier: _channelId,
    presentAlert: true,
    presentBadge: false,
    presentSound: false,
    interruptionLevel: InterruptionLevel.passive,
  );

  try {
    await _plugin.show(
      id: _notificationId,
      title: categoryName,
      body: '$h:$m:$s',
      notificationDetails: const NotificationDetails(android: android, iOS: ios),
    );
  } catch (e) {
    debugPrint('Showing timer notification failed: $e');
  }
}

Future<void> dismissTimerNotification() async {
  try {
    await _plugin.cancel(id: _notificationId);
  } catch (e) {
    debugPrint('Dismissing timer notification failed: $e');
  }
}
