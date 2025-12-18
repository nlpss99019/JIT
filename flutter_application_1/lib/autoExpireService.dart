import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AutoExpireService {
  static final _firestore = FirebaseFirestore.instance;
  static final _uid = FirebaseAuth.instance.currentUser?.uid;

  /// 主控制流程
  static Future<void> runAutoCheck() async {
    if (_uid == null) return;

    //print('🕛 [AutoExpireService] 開始檢查過期與銷毀...');

    await _autoDestroyExpiredProducts();
    await _autoExpireMaterials();

    //print('✅ [AutoExpireService] 自動檢查完成');
  }

  /// 🔹 自動銷毀過期商品
  static Future<void> _autoDestroyExpiredProducts() async {
    final now = DateTime.now();

    final productStockRef = _firestore
        .collection('users')
        .doc(_uid)
        .collection('product_stock');
    final expiredRef = _firestore
        .collection('users')
        .doc(_uid)
        .collection('expired_product_stock');

    // 讀取所有商品庫存（可依實際情況增加篩選條件）
    final snapshot = await productStockRef.get();

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final productCode = data['productCode'] ?? '';
      final productName = data['productName'] ?? '';
      final amount = (data['amount'] ?? 0) as num;

      if (amount <= 0) continue;

      // 取得 producedAt 並轉換成 DateTime
      final producedAt = _asDateTime(data['producedAt']);
      if (producedAt == null) continue;

      // ✅ 正確過期時間：生產當天的 23:59:59
      final expiredAt = DateTime(
        producedAt.year,
        producedAt.month,
        producedAt.day,
        23, 59, 59,
      );

      // 還沒到過期時間 ➜ 跳過
      if (!now.isAfter(expiredAt)) continue;

      // ✅ 檢查同商品同日期是否已有過期紀錄（防重複）
      final existed = await expiredRef
          .where('productCode', isEqualTo: productCode)
          .where('productName', isEqualTo: productName)
          .where('expiredAt', isEqualTo: Timestamp.fromDate(expiredAt))
          .limit(1)
          .get();

      if (existed.docs.isNotEmpty) {
        //print('⚠️ [Skip] $productName ($productCode) 已存在當日過期紀錄');
        continue;
      }

      // ✅ 新增過期紀錄
      await expiredRef.add({
        'productCode': productCode,
        'productName': productName,
        'expiredQty': amount,
        'producedAt': data['producedAt'],
        'expiredAt': Timestamp.fromDate(expiredAt),
        'reason': 'auto',
      });

      //print('🧺 [AutoDestroy] 商品 $productName ($productCode) 已自動銷毀 $amount 份');
    }
  }

  /// 🔹 自動標記過期的原物料
  static Future<void> _autoExpireMaterials() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day, 0, 0, 0);

    final stockRef =
        _firestore.collection('users').doc(_uid).collection('stock');
    final expiredRef =
        _firestore.collection('users').doc(_uid).collection('expired_material_stock');

    final snapshot =
        await stockRef.where('date_exp', isLessThan: Timestamp.fromDate(todayStart)).get();

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final code = data['materialCode'] ?? '';
      final name = data['materialName'] ?? '';
      final supplier = data['supplier'] ?? '';
      final unit = data['unitSmall'] ?? '';
      final remain = (data['remainingTotal'] ?? data['amount'] ?? 0) as num;
      

      if (remain <= 0) continue;

      // ✅ 檢查是否已有該原料的過期紀錄
      final existed = await expiredRef
          .where('materialCode', isEqualTo: code)
          .where('materialName', isEqualTo: name)
          .limit(1)
          .get();

      if (existed.docs.isNotEmpty) continue;

      await expiredRef.add({
        'materialCode': code,
        'materialName': name,
        'supplier': supplier,
        'unit': unit,
        'expiredQty': remain,
        'expiredAt': Timestamp.now(),
        'reason': 'auto',
      });

      await doc.reference.update({'remainingTotal': 0});

      //print('🥫 [AutoExpire] 原物料 $name ($code) 自動過期 $remain $unit');
    }
  }

  /// 🔸 工具方法：安全轉換 Timestamp → DateTime
  static DateTime? _asDateTime(dynamic v) {
    if (v == null) return null;
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    if (v is String) {
      try {
        return DateTime.parse(v);
      } catch (_) {}
    }
    return null;
  }
}
