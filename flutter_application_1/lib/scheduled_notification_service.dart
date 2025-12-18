import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_application_1/main.dart';

class ScheduledNotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation("Asia/Taipei"));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    const iOS = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: android,
      iOS: iOS,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null) {
          final data = jsonDecode(response.payload!);
          final route = data["route"];
          navigatorKey.currentState!.pushNamed(route, arguments: data);
        }
      },
    );
    final androidImplementation = _plugin.resolvePlatformSpecificImplementation <AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      await androidImplementation.requestNotificationsPermission();
    }
  }

  // ---------- 每日 12:00：安全庫存提醒 ----------
  Future<void> scheduleLowStockAlert() async {
    await _scheduleDaily(
      id: 100,
      hour: 14,
      minute: 25,
      title: "⚠️ 要盡快備貨囉~",
      body: "點開訊息查看詳情",
      route: "/SafetyAlertPage",
    );
  }

  // ---------- 每日 12:00：原物料過期提醒 ----------
  Future<void> scheduleExpiredMaterialAlert() async {
    await _scheduleDaily(
      id: 200,
      hour: 12,
      minute: 0,
      title: "哎呀！有原物料悄悄過期啦～",
      body: "小幫手已替你發現並標記過期的原物料，記得查看庫存喔！✨",
      route: "/ExpiredPage",
    );
  }

  // ---------- 即時通知（商品銷毀當下呼叫） ----------
  Future<void> sendDestroyedProductNotification(String productName) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'destroy_channel',
        '銷毀提醒',
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      "廚房小精靈前來提醒✨",
      "已替你清掉過期存貨~（$productName）",
      details,
      payload: jsonEncode({
        "route": "/DestroyedProductHistoryPage",
        "product": productName,
      }),
    );
  }

  // ----------------- 共用每日排程方法 -----------------
  Future<void> _scheduleDaily({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String route,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var schedule = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (schedule.isBefore(now)) schedule = schedule.add(const Duration(days: 1));

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_channel',
        '每日提醒',
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      schedule,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: jsonEncode({"route": route}),
    );
  }
}
