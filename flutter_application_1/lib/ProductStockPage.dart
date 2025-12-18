import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class ProductStockPage extends StatelessWidget {
  const ProductStockPage({super.key});

  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day, 0, 0, 0);
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('商品庫存'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('product_stock')
            .where('producedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
            .where('producedAt', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('今天沒有商品庫存'));
          }

          final Map<String, Map<String, dynamic>> mergedData = {};
          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final code = (data['productCode'] ?? '無代碼').toString();
            final name = (data['productName'] ?? '無名稱').toString();
            final amount = (data['remainingQty'] ?? data['amount'] ?? 0) as num;
            final producedAt = (data['producedAt'] as Timestamp?)?.toDate();

            //if (amount <= 0) continue;

            final key = '$code|$name';
            if (mergedData.containsKey(key)) {

              final existingDate = mergedData[key]!['latestDate'] as DateTime?;
              if (producedAt != null &&
                  (existingDate == null || producedAt.isAfter(existingDate))) {
                mergedData[key]!['latestDate'] = producedAt;
              }
            } else {
              mergedData[key] = {
                'productCode': code,
                'productName': name,
                'amount': amount,
                'latestDate': producedAt,
              };
            }
          }

          final mergedList = mergedData.values.toList()
            ..sort((a, b) {
              final codeA = a['productCode']?.toString() ?? '';
              final codeB = b['productCode']?.toString() ?? '';
              return codeA.compareTo(codeB);
            });

          if (mergedList.isEmpty) {
            return const Center(child: Text('目前無有效庫存'));
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: mergedList.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = mergedList[index];
              final double qty = (item['amount'] ?? 0).toDouble();
              final dateStr = item['latestDate'] != null
                  ? DateFormat('yyyy-MM-dd').format(item['latestDate'])
                  : '未記錄';

              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_radius),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [_cardTop, _cardBottom],
                  ),
                  border: Border.all(color: _cardBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x145A6CEA),
                      blurRadius: 12,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: const Icon(Icons.inventory_2,
                            color: _accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item['productCode']} - ${item['productName']}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF222A41),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _accent.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: _accent.withOpacity(0.25)),
                                  ),
                                  child: Text(
                                    '庫存數量：${qty.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today,
                                        size: 14, color: Colors.black54),
                                    const SizedBox(width: 4),
                                    Text(
                                      dateStr,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
