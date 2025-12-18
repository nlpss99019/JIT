import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_application_1/DestroyedProductHistoryPage.dart';
import 'package:flutter_application_1/ExpiredPage.dart';
import 'package:flutter_application_1/SafetyAlertPage.dart';
import 'LoginScreen.dart';
import 'HomePage.dart';
import 'package:flutter_application_1/scheduled_notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final ScheduledNotificationService notificationService = ScheduledNotificationService();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await notificationService.initialize();
  await Firebase.initializeApp();
  await setupFCM(); 

  notificationService.scheduleLowStockAlert();
  notificationService.scheduleExpiredMaterialAlert();
  runApp(const MyApp());
}

Future<void> setupFCM() async {
  // 1. 處理：App 在背景 (Background) 時，點擊通知
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    _handleMessage(message);
  });

  // 2. 處理：App 被關閉 (Terminated) 時，點擊通知重啟
  final RemoteMessage? initialMessage = await FirebaseMessaging.instance.getInitialMessage();
  if (initialMessage != null) {
    _handleMessage(initialMessage);
  }
}

void _handleMessage(RemoteMessage message) async {
  print("🔥 FCM 收到訊息 Data: ${message.data}");
  // 讀取 Firebase Console 填寫的 "route" 資料
  if (message.data.containsKey('route')) {
    final String route = message.data['route'];
    print("🚀 準備跳轉到路由: $route");

    await Future.delayed(const Duration(milliseconds: 7500));
    try {
      if (navigatorKey.currentState != null) {
        navigatorKey.currentState?.pushNamed(route);
      } else {
        print("❌ navigatorKey.currentState 為 null");
      }
    } catch (e) {
      print("❌ 跳轉失敗: $e");
    }
  } else {
    print("⚠️ 訊息中沒有 'route' 這個 Key");
    // 執行跳轉
    //navigatorKey.currentState?.pushNamed(route);
  }

  
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      routes: {
        '/SafetyAlertPage': (_) => SafetyAlertPage(),
        '/DestroyedProductHistoryPage': (_) => DestroyedProductHistoryPage(),
        '/ExpiredMaterialPage': (_) => ExpiredPage(),
      },
      title: '即時庫 JIT',
      debugShowCheckedModeBanner: false,
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        } else if (snapshot.hasData) {
          final user = snapshot.data!;
          if (user.emailVerified) {
            return const HomePage();
          } else {
            FirebaseAuth.instance.signOut();
            return LoginScreen();
          }
        } else {
          return LoginScreen(); // 尚未登入
        }
      },
    );
  }
}
