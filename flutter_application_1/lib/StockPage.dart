import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'edit_stock.dart';

class StockPage extends StatefulWidget {
  const StockPage({Key? key}) : super(key: key);

  @override
  _StockPageState createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  String _searchKeyword = '';
  Map<String, String> _materialCodeNameMap = {};
  Map<String, int> _materialSafetyMap = {};
  Map<String, String> _materialUnitMap = {};
  Map<String, String> _materialUnitSmallMap = {};
  Map<String, num> _materialUnitCountMap = {};

  @override
  void initState() {
    super.initState();
    _fetchMaterialNames().then((_) => _sweepExpiredMaterials());
  }

  Future<void> _fetchMaterialNames() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials')
        .get();

    setState(() {
      _materialCodeNameMap = {
        for (var doc in snapshot.docs) doc['code'] as String: doc['name'] ?? ''
      };
      _materialSafetyMap = {
        for (var doc in snapshot.docs)
          doc['code'] as String: (doc['safeStock'] ?? 0)
      };
      _materialUnitMap = {
        for (var doc in snapshot.docs)
          doc['code'] as String: (doc['unitBig'] ?? doc['unit'] ?? '') as String
      };
      _materialUnitSmallMap = {
        for (var doc in snapshot.docs)
          doc['code'] as String: (doc['unitSmall'] ?? '') as String
      };
      _materialUnitCountMap = {
        for (var doc in snapshot.docs)
          doc['code'] as String:
              (doc['unitCount'] is num ? doc['unitCount'] as num : 1)
      };
    });
  }

  Future<void> _sweepExpiredMaterials() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);

    final qs = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('stock')
        .where('date_exp', isLessThan: Timestamp.fromDate(startOfToday))
        .where('remainingTotal', isGreaterThan: 0)
        .get();

    if (qs.docs.isEmpty) return;

    final nowTs = Timestamp.now();

    for (var d in qs.docs) {
      final data = d.data();
      final code = data['materialCode'];
      final name = _materialCodeNameMap[code] ?? data['materialName'];
      final int expiredQty = (data['remainingTotal'] ?? 0) as int;
      if (expiredQty <= 0) continue;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('expired_material_stock')
          .add({
        'materialCode': code,
        'materialName': name,
        'supplier': data['factory'] ?? '',
        'expiredQty': expiredQty,
        'unitBig': data['unitBig'] ?? _materialUnitMap[code],
        'unitSmall': data['unitSmall'] ?? _materialUnitSmallMap[code],
        'unitCount': data['unitCount'] ?? _materialUnitCountMap[code],
        'expiredAt': nowTs,
        'sourceStockId': d.id,
        'note': 'auto',
      });

      await d.reference.update({
        'remainingTotal': 0,
        'status': 'expired',
        'expiredLogged': true,
      });
    }
  }

  Color getStockStatusColor(int remaining, int safetyStock) {
    if (remaining == 0) return Colors.red;
    if (safetyStock > 0 && remaining < safetyStock) return Colors.orange;
    return Colors.green;
  }

  String getStockStatusLabel(int remaining, int safetyStock) {
    if (remaining == 0) return '❌ 庫存為 0';
    if (safetyStock > 0 && remaining < safetyStock) return '⚠️ 低於安全庫存';
    if (safetyStock > 0) return '✔️ 庫存充足';
    return '— 未設定安全庫存';
  }

  Widget _stockProgressBar({
    required String code,
    required int remaining,
    required int safety,
  }) {
    final unitSmall = _materialUnitSmallMap[code] ?? '';
    if (safety <= 0) {
      return const Text('未設定安全庫存',
          style: TextStyle(fontSize: 12, color: Colors.black54));
    }

    final ratio = (remaining / safety).clamp(0.0, 1.0);
    final statusColor = getStockStatusColor(remaining, safety);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: ratio.toDouble(),
            backgroundColor: Colors.grey.shade200,
            color: statusColor,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                getStockStatusLabel(remaining, safety),
                style: TextStyle(
                    fontSize: 12,
                    color: statusColor,
                    fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '剩餘 $remaining / 安全 $safety'
              '${unitSmall.isNotEmpty ? ' $unitSmall' : ''}',
              style: TextStyle(
                fontSize: 12,
                color: statusColor, // ✅ 顏色跟進度條同步
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _leftStripe({
    required bool isEarliest,
    required bool isExpired,
    required bool isNearlyExpired,
  }) {
    Color fill = Colors.transparent;
    if (isExpired) fill = Colors.red;
    else if (isEarliest) fill = Colors.orange;
    else if (isNearlyExpired) fill = Colors.orange.shade200;

    return Container(
      width: 6,
      height: 72,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }

  Widget _earliestChip() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text('⏰ 最早到期',
          style: TextStyle(fontSize: 11, color: Colors.red)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Center(child: Text('尚未登入'));

    final now = DateTime.now();
    final nowDate = DateTime(now.year, now.month, now.day);

    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('庫存'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: '搜尋',
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 0, horizontal: 18),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(40),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) => setState(() => _searchKeyword = value),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('stock')
                  .orderBy('date_exp')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final documents = snapshot.data!.docs;
                final Map<String, List<QueryDocumentSnapshot>> grouped = {};

                for (var doc in documents) {
                  final data = doc.data() as Map<String, dynamic>;
                  final code = data['materialCode'];
                  final remaining = data['remainingTotal'] ?? 0;
                  final expDate = (data['date_exp'] as Timestamp?)?.toDate();
                  if (remaining > 0 &&
                      expDate != null &&
                      !expDate.isBefore(now)) {
                    grouped.putIfAbsent(code, () => []).add(doc);
                  }
                }

                final filteredKeys = grouped.keys.where((code) {
                  final name = _materialCodeNameMap[code] ?? '';
                  return code.contains(_searchKeyword) ||
                      name.contains(_searchKeyword);
                }).toList()
                  ..sort((a, b) {
                    final aNum =
                        int.tryParse(RegExp(r'\d+').stringMatch(a) ?? '') ?? 9999;
                    final bNum =
                        int.tryParse(RegExp(r'\d+').stringMatch(b) ?? '') ?? 9999;
                    return aNum.compareTo(bNum);
                  });

                if (filteredKeys.isEmpty) {
                  return const Center(child: Text('查無資料'));
                }

                return ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: filteredKeys.map((code) {
                    final name = _materialCodeNameMap[code] ?? '';
                    final stockList = grouped[code]!;

                    final totalRemaining = stockList.fold<int>(
                        0,
                        (sum, doc) =>
                            sum + ((doc['remainingTotal'] ?? 0) as int));

                    final safetyStock = _materialSafetyMap[code] ?? 0;
                    final statusColor =
                        getStockStatusColor(totalRemaining, safetyStock);

                    DateTime? earliestDate;
                    for (final d in stockList) {
                      final m = d.data() as Map<String, dynamic>;
                      final exp = (m['date_exp'] as Timestamp?)?.toDate();
                      if (exp == null) continue;
                      if (earliestDate == null || exp.isBefore(earliestDate)) {
                        earliestDate = exp;
                      }
                    }
                    int? earliestDaysLeft;
                    if (earliestDate != null) {
                      final eOnly = DateTime(
                          earliestDate.year, earliestDate.month, earliestDate.day);
                      earliestDaysLeft = eOnly.difference(nowDate).inDays;
                    }

                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(_radius),
                        gradient: const LinearGradient(
                          colors: [_cardTop, _cardBottom],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        border: Border.all(color: _cardBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x145A6CEA),
                            blurRadius: 10,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          childrenPadding: const EdgeInsets.only(bottom: 12),
                          title: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 6,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('$code - $name',
                                        style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 6),
                                    _stockProgressBar(
                                      code: code,
                                      remaining: totalRemaining,
                                      safety: safetyStock,
                                    ),
                                    if (earliestDate != null) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.schedule,
                                              size: 14, color: Colors.black54),
                                          const SizedBox(width: 6),
                                          Text(
                                            '最早到期：${DateFormat('yyyy-MM-dd').format(earliestDate)}（剩 ${earliestDaysLeft ?? '-'} 天）',
                                            style: const TextStyle(
                                                fontSize: 12, color: Colors.black54),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                          children: stockList.map((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            final dateIn = (data['date_in'] as Timestamp?)?.toDate();
                            final dateExp = (data['date_exp'] as Timestamp?)?.toDate();
                            final expDateOnly = dateExp != null
                                ? DateTime(dateExp.year, dateExp.month, dateExp.day)
                                : null;
                            final nowDate = DateTime.now();
                            final todayOnly = DateTime(nowDate.year, nowDate.month, nowDate.day);
                            final daysLeft =
                                expDateOnly != null ? expDateOnly.difference(todayOnly).inDays : null;

                            final remaining = data['remainingTotal'] ?? 0;
                            final code = data['materialCode'];
                            final unitSmall = _materialUnitSmallMap[code] ?? '';

                            final bool isEarliest = (earliestDate != null &&
                                dateExp != null &&
                                DateTime(earliestDate.year, earliestDate.month, earliestDate.day)
                                        .difference(DateTime(dateExp.year, dateExp.month, dateExp.day))
                                        .inDays ==
                                    0);

                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _leftStripe(
                                    isEarliest: isEarliest,
                                    isExpired: false,
                                    isNearlyExpired: daysLeft != null && daysLeft <= 3,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              '進貨日: ${dateIn != null ? DateFormat('yyyy-MM-dd').format(dateIn) : '-'}',
                                              style: const TextStyle(fontSize: 14),
                                            ),
                                            const SizedBox(width: 6),
                                            if (isEarliest) _earliestChip(),
                                          ],
                                        ),
                                        Text(
                                          '到期日: ${dateExp != null ? DateFormat('yyyy-MM-dd').format(dateExp) : '-'} （剩餘 ${daysLeft ?? '-'} 天）',
                                          style: const TextStyle(fontSize: 14),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            const Text('數量：', style: TextStyle(fontSize: 14)),
                                            Text(
                                              '$remaining',
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold,
                                                color: _accent,
                                              ),
                                            ),
                                            if (unitSmall.isNotEmpty)
                                              Text(
                                                ' $unitSmall',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
