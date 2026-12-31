import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_scheduler.dart';

/// Zona si no se puede leer la del dispositivo.
const String fallbackTimeZone = 'America/Mexico_City';

/// [ReminderScheduler] con flutter_local_notifications.
class LocalNotificationsScheduler implements ReminderScheduler {
  final FlutterLocalNotificationsPlugin _plugin;
  String _channelName = 'Reminders';
  String _timerChannelName = 'Timer';

  LocalNotificationsScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _channelId = 'habit_reminders';
  static const _timerChannelId = 'habit_timer';

  @override
  Future<void> init({
    required String channelName,
    required String timerChannelName,
    required void Function(String? payload) onTap,
  }) async {
    _channelName = channelName;
    _timerChannelName = timerChannelName;
    await _initTimeZone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Nada de pedir permiso al abrir la app: se pide la primera vez que
        // el usuario activa un recordatorio (requestPermission).
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onTap(r.payload),
    );

    // ¿La app se abrió desde cerrada tocando una notificación?
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      onTap(launch!.notificationResponse?.payload);
    }
  }

  /// Zona del dispositivo (p. ej. "America/Mexico_City"); si no se puede
  /// leer o no existe en la base de datos de zonas, la de respaldo.
  Future<void> _initTimeZone() async {
    tzdata.initializeTimeZones();
    String name;
    try {
      name = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (e) {
      debugPrint('No se pudo leer la zona horaria: $e');
      name = fallbackTimeZone;
    }
    try {
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation(fallbackTimeZone));
    }
  }

  @override
  Future<void> cancelAll() async {
    for (final n in await _plugin.pendingNotificationRequests()) {
      if (n.id != timerNotificationId) await _plugin.cancel(id: n.id);
    }
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String payload,
    NotificationKind kind = NotificationKind.reminder,
  }) async {
    final timer = kind == NotificationKind.timer;
    final exact =
        timer &&
        (await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.canScheduleExactNotifications() ??
            false);
    return _plugin.zonedSchedule(
      id: id,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          timer ? _timerChannelId : _channelId,
          timer ? _timerChannelName : _channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: timer
            ? const DarwinNotificationDetails(
                presentAlert: false,
                presentBanner: false,
                presentList: false,
                presentSound: true,
                interruptionLevel: InterruptionLevel.active,
              )
            : const DarwinNotificationDetails(),
      ),
      // Los recordatorios, inexactos: no requieren el permiso de alarmas
      // exactas en Android.
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
      payload: payload,
    );
  }

  @override
  Future<bool> requestPermission() async {
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return true;
  }

  @override
  Future<void> openSettings() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.openAppNotificationSettings();
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.openAppNotificationSettings();
  }
}
