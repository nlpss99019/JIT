import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../scheduled_notification_service.dart';


class DestroyProductPage extends StatefulWidget {
  const DestroyProductPage({super.key});

  @override
  State<DestroyProductPage> createState() => _DestroyProductPageState();
}

class _DestroyProductPageState extends State<DestroyProductPage> {
  final notificationService = ScheduledNotificationService();

  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  final uid = FirebaseAuth.instance.currentUser!.uid;

  Future<void> _destroyAllTodayStocks(BuildContext context) async {
    try {
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final endOfDay =
          DateTime(today.year, today.month, today.day, 23, 59, 59);

      final qs = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('product_stock')
          .where('producedAt',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('producedAt',
              isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
          .get();

      if (qs.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('今天沒有可銷毀的商品庫存')),
        );
        return;
      }

      final now = Timestamp.now();
      int index = 0;
      while (index < qs.docs.length) {
        final batch = FirebaseFirestore.instance.batch();
        final end =
            (index + 500 < qs.docs.length) ? index + 500 : qs.docs.length;

        for (int i = index; i < end; i++) {
          final doc = qs.docs[i];
          final data = doc.data() as Map<String, dynamic>;

          final destroyedRef = FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('destroyed_product_log')
              .doc();

          batch.set(destroyedRef, {
            'productCode': data['productCode'],
            'productName': data['productName'],
            'destroyQty': data['amount'],
            'producedAt': data['producedAt'],
            'destroyedAt': now,
            'reason': 'manual',
            'sourceDocId': doc.id,
          });

          batch.delete(doc.reference);
        }

        await batch.commit();
        index = end;
      }

      await notificationService.sendDestroyedProductNotification("今日商品庫存");

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已銷毀今天所有商品庫存')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('銷毀失敗：$e')),
      );
    }
  }

  Future<void> _confirmDestroy(BuildContext context) async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('⚠️ 確定要銷毀？'),
        content: const Text('此操作將刪除今天所有商品庫存。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 246, 246, 246)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('繼續'),
          ),
        ],
      ),
    );
    if (step1 != true) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('⚠️ 第二次確認'),
        content: const Text('銷毀後資料無法復原，確定要繼續嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 255, 255, 255)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('我明白，繼續'),
          ),
        ],
      ),
    );
    if (step2 != true) return;

    final step3 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('🚨 最後確認'),
        content: const Text(
            '這是最後一次確認，確定要「一鍵銷毀」今天所有商品庫存嗎？\n此操作無法復原！'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('確定銷毀'),
          ),
        ],
      ),
    );
    if (step3 == true) {
      await _destroyAllTodayStocks(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay =
        DateTime(today.year, today.month, today.day, 23, 59, 59);

    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('商品庫存銷毀'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
            tooltip: '一鍵銷毀今天所有商品庫存',
            onPressed: () => _confirmDestroy(context),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('product_stock')
            .where('producedAt',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
            .where('producedAt',
                isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('今天沒有商品庫存資料'));
          }

          final Map<String, Map<String, dynamic>> merged = {};
          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final code = data['productCode'] ?? '無代碼';
            final name = data['productName'] ?? '無名稱';
            final amount = (data['amount'] ?? 0) as num;
            final producedAt = (data['producedAt'] as Timestamp?)?.toDate();

            final key = '$code|$name';
            if (merged.containsKey(key)) {
              merged[key]!['amount'] += amount;
              final current = merged[key]!['latestDate'] as DateTime?;
              if (producedAt != null &&
                  (current == null || producedAt.isAfter(current))) {
                merged[key]!['latestDate'] = producedAt;
              }
            } else {
              merged[key] = {
                'code': code,
                'name': name,
                'amount': amount,
                'latestDate': producedAt,
              };
            }
          }

          final list = merged.values.toList()
            ..sort((a, b) => a['code'].compareTo(b['code']));

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = list[index];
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
                              '${item['code']} - ${item['name']}',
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
                                    '庫存數量：${item['amount']}',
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
