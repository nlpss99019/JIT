import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class DestroyedProductHistoryPage extends StatefulWidget {
  const DestroyedProductHistoryPage({super.key});

  @override
  State<DestroyedProductHistoryPage> createState() =>
      _DestroyedProductHistoryPageState();
}

class _DestroyedProductHistoryPageState
    extends State<DestroyedProductHistoryPage> {
  final _uid = FirebaseAuth.instance.currentUser!.uid;

  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _accentBlue = Color(0xFF3B82F6);
  static const Color _accentRed = Color(0xFFEF4444);

  int _weekOffset = 0;
  String _selectedProduct = '全部'; // 🔹 下拉選單選擇的商品代號

  DateTime get _monday {
    final now = DateTime.now().subtract(Duration(days: 7 * _weekOffset));
    return now.subtract(Duration(days: now.weekday - 1));
  }

  DateTime get _sunday => _monday.add(const Duration(days: 6));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        backgroundColor: _bgTop,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '商品銷毀紀錄查詢',
          style: TextStyle(color: Colors.black87),
        ),
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: Column(
        children: [
          // 📅 週期選擇列 + 下拉選單
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: _bgTop,
            child: Column(
              children: [
                // 🗓️ 週期控制
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => setState(() => _weekOffset += 1),
                    ),
                    const Icon(Icons.calendar_month, color: Colors.black54),
                    const SizedBox(width: 8),
                    Text(
                      '顯示週期：${DateFormat('MM/dd').format(_monday)} ~ ${DateFormat('MM/dd').format(_sunday)}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () {
                        if (_weekOffset > 0) setState(() => _weekOffset -= 1);
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                // 🔽 下拉選單（商品搜尋）
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(_uid)
                      .collection('products')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const CircularProgressIndicator();
                    }

                    // 🔹 取得商品清單
                    final items = [
                      {'code': '全部', 'name': '全部商品'},
                      ...snapshot.data!.docs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return {
                          'code': data['code'] ?? '',
                          'name': data['name'] ?? '',
                        };
                      }).where((e) => e['code']!.isNotEmpty),
                    ];

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: DropdownButtonFormField<String>(
                        decoration: InputDecoration(
                          labelText: '選擇商品',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Color(0xFF3B82F6)),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        dropdownColor: Colors.white,
                        value: _selectedProduct,
                        icon: const Icon(Icons.arrow_drop_down,
                            color: Color(0xFF3B82F6)),
                        items: items
                            .map((p) => DropdownMenuItem<String>(
                                  value: p['code'],
                                  child: Text(
                                    '${p['code']} - ${p['name']}',
                                    style: const TextStyle(
                                        color: Color(0xFF1E3A8A),
                                        fontWeight: FontWeight.w500),
                                  ),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedProduct = val!;
                          });
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // 📋 銷毀紀錄列表
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _loadDestroyedRecords(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('本週沒有銷毀紀錄',
                        style: TextStyle(color: Colors.black54)),
                  );
                }

                // 🔹 整理與過濾資料
                final records = docs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final reason = data['reason'] ?? '未知';
                  final isAuto =
                      reason.toString().toLowerCase().contains('auto');

                  final qty = data['destroyQty'] ??
                      data['expiredQty'] ??
                      data['destroyedQty'] ??
                      data['amount'] ??
                      0;

                  return {
                    'productCode': data['productCode'] ?? '',
                    'productName': data['productName'] ?? '',
                    'qty': qty,
                    'reason': reason,
                    'isAuto': isAuto,
                    'timestamp': _parseDate(data),
                  };
                }).where((r) {
                  final qty = r['qty'] ?? 0;
                  final isAuto = r['isAuto'] as bool;
                  if (isAuto && (qty == 0 || qty == 0.0)) return false;

                  // 🔸 商品篩選（全部 or 指定商品）
                  if (_selectedProduct != '全部' &&
                      r['productCode'] != _selectedProduct) {
                    return false;
                  }

                  return true;
                }).toList();

                records.sort((a, b) => (b['timestamp'] as DateTime)
                    .compareTo(a['timestamp'] as DateTime));

                if (records.isEmpty) {
                  return const Center(
                    child: Text('沒有符合條件的紀錄',
                        style: TextStyle(color: Colors.black54)),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    final r = records[index];
                    final productCode = r['productCode'];
                    final productName = r['productName'];
                    final qty = r['qty'];
                    final isAuto = r['isAuto'] as bool;
                    final ts = r['timestamp'] as DateTime;
                    final timeStr = DateFormat('yyyy-MM-dd HH:mm').format(ts);
                    final labelColor = isAuto ? _accentBlue : _accentRed;
                    final labelText = isAuto ? '自動過期' : '手動銷毀';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _cardTop,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('$productCode - $productName',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                              Text(timeStr,
                                  style: const TextStyle(
                                      color: Colors.black54, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _accentBlue.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text('銷毀總量：$qty 份',
                                    style: TextStyle(
                                        color: _accentBlue,
                                        fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 10),
                              Text(labelText,
                                  style: TextStyle(
                                      color: labelColor,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 📡 同時讀取 destroyed_product_log（手動）與 expired_product_stock（自動）
  Stream<QuerySnapshot> _loadDestroyedRecords() {
    final start = DateTime(_monday.year, _monday.month, _monday.day);
    final end =
        DateTime(_sunday.year, _sunday.month, _sunday.day, 23, 59, 59, 999);

    final destroyed = FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('destroyed_product_log')
        .where('destroyedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('destroyedAt', isLessThanOrEqualTo: Timestamp.fromDate(end))
        .snapshots();

    final expired = FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('expired_product_stock')
        .where('expiredAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('expiredAt', isLessThanOrEqualTo: Timestamp.fromDate(end))
        .snapshots();

    return CombineStream([destroyed, expired]);
  }

  /// 🔧 解析時間欄位
  DateTime _parseDate(Map<String, dynamic> data) {
    final keys = ['destroyedAt', 'expiredAt', 'createdAt', 'timestamp'];
    for (final k in keys) {
      if (data.containsKey(k)) {
        final v = data[k];
        if (v is Timestamp) return v.toDate();
        if (v is DateTime) return v;
      }
    }
    return DateTime.now();
  }
}

/// 🌈 合併 Stream 工具
class CombineStream extends Stream<QuerySnapshot> {
  final List<Stream<QuerySnapshot>> streams;
  CombineStream(this.streams);

  @override
  StreamSubscription<QuerySnapshot> listen(void Function(QuerySnapshot)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    final controller = StreamController<QuerySnapshot>();
    final List<QueryDocumentSnapshot> allDocs = [];

    for (final s in streams) {
      s.listen((snapshot) {
        allDocs.addAll(snapshot.docs);
        final merged = _FakeQuerySnapshot(List.from(allDocs));
        controller.add(merged);
      });
    }

    return controller.stream.listen(onData,
        onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }
}

class _FakeQuerySnapshot extends QuerySnapshot {
  final List<QueryDocumentSnapshot> _docs;
  _FakeQuerySnapshot(this._docs);

  @override
  List<QueryDocumentSnapshot> get docs => _docs;

  @override
  SnapshotMetadata get metadata => throw UnimplementedError();

  @override
  Query get query => throw UnimplementedError();

  @override
  List<DocumentChange> get docChanges => [];

  @override
  int get size => _docs.length;
}
