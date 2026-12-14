import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const _notificationId = 1;
const _channelId = 'timer_running';
const _stopActionId = 'stop';
const _switchActionId = 'switch';

final _plugin = FlutterLocalNotificationsPlugin();
const _liveActivityChannel = MethodChannel('com.lehrerzeit/live_activity');

/// Called when the user taps Stop or Switch in the lock-screen notification.
void Function(String actionId)? onNotificationAction;

Future<void> initTimerNotifications() async {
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
    settings: InitializationSettings(iOS: ios),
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

  const ios = DarwinNotificationDetails(
    categoryIdentifier: _channelId,
    presentAlert: true,
    presentBadge: false,
    presentSound: false,
    interruptionLevel: InterruptionLevel.passive,
  );

  await _plugin.show(
    id: _notificationId,
    title: categoryName,
    body: '$h:$m:$s',
    notificationDetails: const NotificationDetails(iOS: ios),
  );
}

Future<void> dismissTimerNotification() async {
  await _plugin.cancel(id: _notificationId);
}
