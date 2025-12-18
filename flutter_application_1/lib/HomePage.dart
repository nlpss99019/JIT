import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_application_1/LoginScreen.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/QueryMenu.dart';
import 'MasterMenu.dart';
import 'StockMenu.dart';
import 'SalesForecastpage.dart';
import 'historystock.dart';
import 'historysales.dart';
import 'ExportPurchasePage.dart';
import 'autoExpireService.dart';
import 'dart:convert';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 獲取從通知或本地通知 payload 傳遞的參數
    final arguments = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    
    // 假設通知數據結構為: {'route': '/detail', 'id': 'M001', 'type': 'safetyWarn'}
    final itemId = arguments?['id'] ?? 'N/A';
    final itemType = arguments?['type'] ?? 'N/A';
    final title = arguments?['title'] ?? '通知詳情';
    
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('通知目標項目 ID: $itemId', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              Text('通知類別: $itemType', style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 20),
              const Text('此頁面由點擊外部通知觸發，您可以在這裡顯示更詳細的物料資訊。', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomePageState extends State<HomePage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _accent = Color(0xFF3B82F6);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const double _cardRadius = 20;

  bool _dialogShown = false;

  final _masterKey = GlobalKey();
  final _queryKey = GlobalKey();
  final _stockKey = GlobalKey();
  final _forecastKey = GlobalKey();
  final _logoutKey = GlobalKey();
  final _bellKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await AutoExpireService.runAutoCheck();
      _checkExpiringMaterials();
    });
  }

  int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is double) return v.floor();
    return int.tryParse('$v') ?? 0;
  }

  DateTime? _readExp(Map<String, dynamic> data) {
    final v = data['date_exp'] ?? data['dateExp'];
    if (v is Timestamp) return v.toDate();
    return null;
  }

  int _readSafeStock(Map<String, dynamic> m) {
    final cand = [m['safeStock'], m['safetyStock']];
    for (final v in cand) {
      final n = _toInt(v);
      if (n > 0) return n;
    }
    return 0;
  }

  TextStyle get _dialogLineStyle =>
      Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15.5, height: 1.25) ??
      const TextStyle(fontSize: 15.5, height: 1.25);

  Widget _bulletLine(String text, Color color) {
    return RichText(
      text: TextSpan(
        style: _dialogLineStyle.copyWith(color: color),
        children: [
          const TextSpan(text: '• '),
          TextSpan(text: text),
        ],
      ),
    );
  }

Future<({
  List<String> expired,
  List<String> expiring,
  List<String> safety,
  List<String> safetyWarn,
  List<String> safetyOk,
})> _gatherAlerts() async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) {
    return (
      expired: <String>[],
      expiring: <String>[],
      safety: <String>[],
      safetyWarn: <String>[],
      safetyOk: <String>[]
    );
  }

  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day, 0, 0, 0);
  final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
  final threeDaysLater = todayStart.add(const Duration(days: 3));

  // 🔹 抓 materials 資料，讀安全庫存
  final matsSnap = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('materials')
      .get();

  final Map<String, int> safeByCode = {};
  final Map<String, String> nameByCode = {};
  for (final d in matsSnap.docs) {
    final m = d.data();
    final code = (m['code'] ?? '').toString().trim();
    final name = (m['name'] ?? '').toString().trim();
    final safe = _readSafeStock(m);
    if (code.isNotEmpty) {
      safeByCode[code] = safe;
      nameByCode[code] = name.isEmpty ? code : name;
    }
  }

  // 🔹 抓目前 stock 狀態（未過期 / 即將過期）
  final stockSnap = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('stock')
      .get();

  final expired = <String>[]; // 🔹 改從 expired_material_stock 抓
  final expiringPairs = <({String text, DateTime date})>[];

  final Map<String, int> remainSumByKey = {};
  final Map<String, DateTime?> earliestExpByKey = {};
  final Map<String, String> displayNameByKey = {};

  for (final doc in stockSnap.docs) {
    final data = doc.data();
    final name = (data['materialName'] ?? '未知品項').toString().trim();
    final code = (data['materialCode'] ?? '').toString().trim();
    final qty = _toInt(data['remainingTotal']);
    final exp = _readExp(data);
    if (exp == null) continue;

    final dateOnly = DateTime(exp.year, exp.month, exp.day);
    final dateStr = dateOnly.toString().split(' ')[0];
    final displayText = '$name（$dateStr 到期，剩餘量：$qty）';

    if (!dateOnly.isBefore(todayStart) && dateOnly.isBefore(threeDaysLater)) {
      if (qty > 0) expiringPairs.add((text: displayText, date: dateOnly));
    }

    if ((dateOnly.isAfter(todayStart) || dateOnly.isAtSameMomentAs(todayStart)) && qty > 0) {
      final key = code.isNotEmpty ? code : name;
      remainSumByKey[key] = (remainSumByKey[key] ?? 0) + qty;
      final curEarliest = earliestExpByKey[key];
      if (curEarliest == null || dateOnly.isBefore(curEarliest)) {
        earliestExpByKey[key] = dateOnly;
      }
      displayNameByKey[key] = nameByCode[code] ?? name;
    }
  }

  expiringPairs.sort((a, b) => a.date.compareTo(b.date));
  final expiring = expiringPairs.map((e) => e.text).toList();

  // 🔹 新增：從 expired_material_stock 撈今日過期
  final expiredSnap = await FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('expired_material_stock')
      .where('expiredAt', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
      .where('expiredAt', isLessThanOrEqualTo: Timestamp.fromDate(todayEnd))
      .get();

  for (final doc in expiredSnap.docs) {
    final data = doc.data();
    final name = data['materialName'] ?? '未知品項';
    final code = data['materialCode'] ?? '-';
    final qty = _toInt(data['expiredQty']);
    final date = (data['expiredAt'] as Timestamp?)?.toDate();
    final dateStr = date != null ? DateFormat('yyyy-MM-dd').format(date) : '-';
    expired.add('$name（$dateStr 到期，過期量：$qty）');
  }

  // 🔹 安全庫存判斷保持不變
  final zeroList = <String>[];
  final belowList = <String>[];
  final okList = <String>[];

  String _line(String key, String disp, int sum, int safe) {
    final earliest = earliestExpByKey[key];
    final expStr = earliest == null ? '-' : earliest.toString().split(' ')[0];
    return '$key - $disp（最早到期：$expStr，剩餘量：$sum / 安全庫存：$safe）';
  }

  for (final e in safeByCode.entries) {
    final code = e.key;
    final safe = e.value;
    final sum = remainSumByKey[code] ?? 0;
    final disp = displayNameByKey[code] ?? nameByCode[code] ?? code;

    if (sum == 0) {
      zeroList.add(_line(code, disp, sum, safe));
    } else if (safe > 0 && sum < safe) {
      belowList.add(_line(code, disp, sum, safe));
    } else if (safe > 0) {
      okList.add(_line(code, disp, sum, safe));
    }
  }

  return (
    expired: expired,
    expiring: expiring,
    safety: zeroList,
    safetyWarn: belowList,
    safetyOk: okList
  );
}


  Future<void> _checkExpiringMaterials() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || _dialogShown) return;

    final prefs = await SharedPreferences.getInstance();
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (prefs.getBool('noReminder_$todayKey') == true) return;

    final alerts = await _gatherAlerts();

    if (alerts.expired.isNotEmpty ||
        alerts.expiring.isNotEmpty ||
        alerts.safety.isNotEmpty ||
        alerts.safetyWarn.isNotEmpty) {
      _dialogShown = true;
      _showExpiryDialog(
        alerts.expired,
        alerts.expiring,
        prefs,
        todayKey,
        safety: alerts.safety,
        safetyWarn: alerts.safetyWarn,
        safetyOk: const [],
      );
    }
  }

  Future<void> _manualShowReminder() async {
    final alerts = await _gatherAlerts();
    if (alerts.expired.isNotEmpty ||
        alerts.expiring.isNotEmpty ||
        alerts.safety.isNotEmpty ||
        alerts.safetyWarn.isNotEmpty ||
        alerts.safetyOk.isNotEmpty) {
      _showExpiryDialog(
        alerts.expired,
        alerts.expiring,
        null,
        null,
        safety: alerts.safety,
        safetyWarn: alerts.safetyWarn,
        safetyOk: alerts.safetyOk,
      );
    } else {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => const AlertDialog(
          title: Text('✅ 今日沒有過期提醒'),
          content: Text('目前沒有原物料過期或即將過期，也無安全庫存不足。'),
        ),
      );
    }
  }

  void _showExpiryDialog(
    List<String> expired,
    List<String> expiring,
    SharedPreferences? prefs,
    String? todayKey, {
    List<String>? safety,
    List<String>? safetyWarn,
    List<String>? safetyOk,
  }) {
    bool _dontRemindToday = false;
    final sRed = safety ?? const <String>[];
    final sOrange = safetyWarn ?? const <String>[];

    showDialog(
      context: context,
      builder: (context) {
        final scale = MediaQuery.of(context).textScaleFactor.clamp(1.0, 1.2).toDouble();
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaleFactor: scale),
          child: StatefulBuilder(builder: (context, setState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              title: const Text('⚠️ 原物料提醒'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (sRed.isNotEmpty) ...[
                      Text('❗ 庫存不足：',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: Colors.red.shade600)),
                      ...sRed.map((e) => _bulletLine(e, Colors.red.shade600)),
                      const SizedBox(height: 12),
                    ],
                    if (sOrange.isNotEmpty) ...[
                      Text('⚠️ 低於安全庫存：',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: Colors.orange.shade700)),
                      ...sOrange.map((e) => _bulletLine(e, Colors.orange.shade700)),
                      const SizedBox(height: 12),
                    ],
                    if (expired.isNotEmpty) ...[
                      const Text('❌ 已過期（今日）：',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      ...expired.map((e) => Text('• $e', style: _dialogLineStyle)),
                      const SizedBox(height: 12),
                    ],
                    if (expiring.isNotEmpty) ...[
                      const Text('⏰ 即將過期（3 日內）：',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      ...expiring.map((e) => Text('• $e', style: _dialogLineStyle)),
                      const SizedBox(height: 12),
                    ],
                    if (prefs != null && todayKey != null)
                      Row(
                        children: [
                          Checkbox(
                            value: _dontRemindToday,
                            onChanged: (val) {
                              setState(() => _dontRemindToday = val ?? false);
                            },
                          ),
                          const Text('今日不再提醒'),
                        ],
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    if (prefs != null && todayKey != null && _dontRemindToday) {
                      prefs.setBool('noReminder_$todayKey', true);
                    }
                    Navigator.of(context).pop();
                  },
                  child: const Text('我知道了'),
                ),
              ],
            );
          }),
        );
      },
    );
  }

  void _logout(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('登出失敗（signOut 發生錯誤）')));
      }
      return;
    }

    if (!context.mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (context) => LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title: const Text('首頁', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          KeyedSubtree(
            key: _bellKey,
            child: IconButton(
              icon: const Icon(Icons.notifications_active),
              tooltip: '今日提醒',
              color: _accent,
              onPressed: _manualShowReminder,
            ),
          ),
          const SizedBox(width: 4),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE6EBF4)),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient:
              LinearGradient(colors: [_bgTop, _bgBottom], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: GridView.count(
          crossAxisCount: 2,
          padding: const EdgeInsets.all(20),
          mainAxisSpacing: 20,
          crossAxisSpacing: 20,
          children: [
            KeyedSubtree(
              key: _masterKey,
              child: _buildIconButton(
                context,
                Icons.folder_open,
                '主檔資料',
                () {
                  Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const MasterMenu()));
                },
              ),
            ),
            KeyedSubtree(
              key: _queryKey,
              child: _buildIconButton(
                context,
                Icons.search,
                '查詢',
                () {
                  Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const QueryMenu()));
                },
              ),
            ),
            KeyedSubtree(
              key: _stockKey,
              child: _buildIconButton(
                context,
                Icons.inventory,
                '庫存異動管理',
                () {
                  Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const StockMenu()));
                },
              ),
            ),
            KeyedSubtree(
              key: _forecastKey,
              child: _buildIconButton(
                context,
                Icons.bar_chart,
                '銷貨預測',
                () {
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const SalesForecastPage()));
                },
              ),
            ),
            _buildIconButton(
              context,
              Icons.assignment_outlined,
              '輸出採購建議',
              () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ExportPurchasePage()));
              },
            ),
            KeyedSubtree(
              key: _logoutKey,
              child: _buildIconButton(
                context,
                Icons.logout,
                '登出',
                () {
                  _logout(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(_cardRadius),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_cardRadius),
            gradient: const LinearGradient(
              colors: [_cardTop, _cardBottom],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: _cardBorder, width: 1),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 6))
            ],
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 40, color: _accent),
                  const SizedBox(height: 10),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: Colors.black87)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
