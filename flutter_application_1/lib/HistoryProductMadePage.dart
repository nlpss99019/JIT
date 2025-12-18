import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class HistoryProductMadePage extends StatefulWidget {
  const HistoryProductMadePage({super.key});

  @override
  State<HistoryProductMadePage> createState() => _HistoryProductMadePageState();
}

class _HistoryProductMadePageState extends State<HistoryProductMadePage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _accent = Color(0xFF3B82F6);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _appBarColor = Color(0xFFF3F4F6);
  static const double _cardRadius = 20;

  String? _selectedProductCode;
  String? _selectedProductName;

  List<Map<String, dynamic>> _productList = [];
  List<Map<String, dynamic>> _historyList = [];

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  Future<void> _fetchProducts() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .orderBy('code')
        .get();

    setState(() {
      _productList = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'code': data['code'],
          'name': data['name'],
        };
      }).toList();
    });
  }

  // ✅ 改成讀取 make_product_log，並加上安全修正
  Future<void> _fetchHistory() async {
    if (_selectedProductCode == null) return;

    setState(() {
      _loading = true;
      _historyList = [];
    });

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final code = _selectedProductCode!.trim(); // ✅ 清除多餘空白

      debugPrint('🔍 查詢商品代碼：$code');

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('make_product_log') // ✅ 改為讀取歷史製作紀錄集合
          .where('productCode', isEqualTo: code)
          .orderBy('producedAt', descending: true)
          .get();

      debugPrint('📦 查詢結果筆數：${snapshot.docs.length}');

      final list = snapshot.docs.map((doc) {
        final data = doc.data();

        // 安全轉型 amount
        final dynamic raw = data['amount'] ?? 0;
        final int amount = raw is int
            ? raw
            : (raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0);

        // producedAt：確保是 DateTime
        DateTime producedAt = DateTime.now();
        if (data['producedAt'] is Timestamp) {
          producedAt = (data['producedAt'] as Timestamp).toDate();
        } else if (data['producedAt'] is String) {
          try {
            producedAt = DateTime.parse(data['producedAt']);
          } catch (_) {}
        }

        return {
          'amount': amount,
          'producedAt': producedAt,
          'note': data['note'],
        };
      }).toList();

      setState(() {
        _historyList = list;
        _loading = false;
      });
    } catch (e) {
      debugPrint('⚠️ Error loading make_product_log: $e');
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy/MM/dd HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('歷史商品製作紀錄'),
        backgroundColor: _appBarColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.black87,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              _card(
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('請選擇商品',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedProductCode,
                        isExpanded: true,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.shopping_bag_outlined),
                          hintText: '請選擇商品',
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: _productList
                            .map(
                              (p) => DropdownMenuItem<String>(
                                value: p['code'] as String,
                                child:
                                    Text('${p['code']} - ${p['name'] ?? ''}'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          final selected =
                              _productList.firstWhere((e) => e['code'] == value);
                          setState(() {
                            _selectedProductCode = value;
                            _selectedProductName = selected['name'];
                          });
                          _fetchHistory();
                        },
                      ),
                      if (_selectedProductName != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Text('商品：',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            Expanded(
                              child: Text(
                                _selectedProductName!,
                                style:
                                    const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            IconButton(
                              tooltip: '重新整理',
                              icon: const Icon(Icons.refresh),
                              onPressed: _fetchHistory,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _historyList.isEmpty
                        ? _emptyState()
                        : RefreshIndicator(
                            onRefresh: () async => _fetchHistory(),
                            child: ListView.separated(
                              padding: const EdgeInsets.only(bottom: 8),
                              itemCount: _historyList.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final item = _historyList[index];
                                final dt = item['producedAt'] as DateTime;
                                final note = (item['note'] as String?)?.trim();
                                return _card(
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        14, 12, 14, 12),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            color: _accent.withOpacity(.08),
                                          ),
                                          child: const Icon(Icons.history,
                                              color: _accent),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  const Text('製作數量',
                                                      style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700)),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    '：${item['amount']}',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                  '時間：${dateFormat.format(dt)}'),
                                              if (note != null &&
                                                  note.isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text('備註：$note'),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_cardRadius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_cardTop, _cardBottom],
        ),
        border: Border.all(color: _cardBorder),
      ),
      child: child,
    );
  }

  Widget _emptyState() {
    return Center(
      child: _card(
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.inbox_outlined),
              SizedBox(width: 8),
              Text('尚無資料'),
            ],
          ),
        ),
      ),
    );
  }
}