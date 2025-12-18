import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SalesPage extends StatefulWidget {
  const SalesPage({super.key});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _cardBg1 = Colors.white;
  static const Color _cardBg2 = Color(0xFFF8FAFF);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  String? _selectedProductId;
  final TextEditingController _quantityController = TextEditingController();
  int? _currentStock;
  String? _shortageMsg;

  List<Map<String, dynamic>> _bom = [];
  Map<String, int> _materialStockMap = {};
  bool _loadingMaterials = false;

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  Future<void> _fetchStock() async {
    if (_selectedProductId == null) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));

    final snapshot = await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('product_stock')
        .where('productCode', isEqualTo: _selectedProductId)
        .where('producedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
        .where('producedAt', isLessThan: Timestamp.fromDate(tomorrowStart))
        .get();

    final total = snapshot.docs.fold<int>(0, (sum, doc) {
      final data = doc.data() as Map<String, dynamic>;
      return sum + _toInt(data['remainingQty'] ?? data['amount'] ?? 0);
    });

    if (!mounted) return;
    setState(() {
      _currentStock = total;
      _shortageMsg = null;
    });
  }

  Future<void> _fetchProductBOMAndMaterialStocks() async {
    if (_selectedProductId == null) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _loadingMaterials = true;
      _bom = [];
      _materialStockMap = {};
    });

    final productDoc = await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('products').doc(_selectedProductId)
        .get();

    final p = productDoc.data() ?? {};
    final List<Map<String, dynamic>> bom =
        List<Map<String, dynamic>>.from(p['materials'] ?? []);

    final Map<String, int> stockMap = {};
    final nowTs = Timestamp.now();

    for (final m in bom) {
      final code = m['materialCode'] ?? m['code'];
      if (code == null) continue;

      final stockSnap = await FirebaseFirestore.instance
          .collection('users').doc(uid)
          .collection('stock')
          .where('materialCode', isEqualTo: code)
          .where('date_exp', isGreaterThan: nowTs)
          .get();

      final total = stockSnap.docs.fold<int>(0, (sum, d) {
        final data = d.data() as Map<String, dynamic>;
        return sum + _toInt(data['remainingTotal'] ?? 0);
      });

      stockMap[code] = total;
    }

    if (!mounted) return;
    setState(() {
      _bom = bom;
      _materialStockMap = stockMap;
      _loadingMaterials = false;
    });
  }

  Future<int> _computeMaxProducibleForProduct(String productId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 0;

    final productDoc = await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('products').doc(productId)
        .get();
    final pdata = productDoc.data() ?? {};
    final List<Map<String, dynamic>> bom =
        List<Map<String, dynamic>>.from(pdata['materials'] ?? []);
    if (bom.isEmpty) return 0;

    int? minByMaterial;
    final nowTs = Timestamp.now();

    for (final m in bom) {
      final code = m['materialCode'] ?? m['code'];
      if (code == null) continue;

      final per = m['quantity'];
      final double perProductQty = per is num
          ? per.toDouble()
          : (per is String ? double.tryParse(per) ?? 0 : 0);
      if (perProductQty <= 0) continue;

      final stockSnap = await FirebaseFirestore.instance
          .collection('users').doc(uid)
          .collection('stock')
          .where('materialCode', isEqualTo: code)
          .where('date_exp', isGreaterThan: nowTs)
          .get();

      final double totalAvailable = stockSnap.docs.fold<double>(0.0, (sum, d) {
        final data = d.data() as Map<String, dynamic>;
        final v = data['remainingTotal'];
        final double val = v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);
        return sum + val;
      });

      final int producible = (totalAvailable / perProductQty).floor();
      minByMaterial = minByMaterial == null
          ? producible
          : (producible < minByMaterial! ? producible : minByMaterial);
    }

    return minByMaterial ?? 0;
  }

  // ✅ 改良後版本
  Future<void> _confirmSale() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final qty = int.tryParse(_quantityController.text) ?? 0;
    if (_selectedProductId == null || qty <= 0) return;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));

    final productStockRef = FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('product_stock');

    final snapshot = await productStockRef
        .where('productCode', isEqualTo: _selectedProductId)
        .where('producedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
        .where('producedAt', isLessThan: Timestamp.fromDate(tomorrowStart))
        .orderBy('producedAt')
        .get();

    final docs = snapshot.docs;

    int available = docs.fold(0, (sum, doc) {
      final data = doc.data() as Map<String, dynamic>;
      return sum + _toInt(data['remainingQty'] ?? data['amount'] ?? 0);
    });

    if (available < qty) {
      final int maxMake = await _computeMaxProducibleForProduct(_selectedProductId!);
      final int totalPossible = available + maxMake;

      if (totalPossible >= qty) {
        setState(() {
          _shortageMsg =
              '⚠ 當日成品庫存不足，僅剩 $available 份；依 BOM 與原料可用量，現場最多可再製作 $maxMake 份，合計可供應 $totalPossible 份。';
        });
      } else {
        final int stillShort = qty - totalPossible;
        setState(() {
          _shortageMsg =
              '❌ 目前可供應 $totalPossible 份（庫存 $available、現做 $maxMake），仍短缺 $stillShort 份（原料不足）。';
        });
      }
      return;
    }

    // 🔹 扣除商品庫存
    int remainingToDeduct = qty;
    for (final doc in docs) {
      if (remainingToDeduct <= 0) break;

      final data = doc.data() as Map<String, dynamic>;
      final docRef = doc.reference;
      final curr = _toInt(data['remainingQty'] ?? data['amount'] ?? 0);
      if (curr <= 0) continue;

      final take = curr >= remainingToDeduct ? remainingToDeduct : curr;
      final newRemaining = curr - take;

      await docRef.update({
        'remainingQty': newRemaining,
        'amount': newRemaining, // ✅ 同步更新商品庫存數量
        if (newRemaining == 0) 'isClosed': true,
      });

      remainingToDeduct -= take;
    }

    // 🔹 寫入銷貨紀錄
    await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('sales')
        .add({
      'productId': _selectedProductId,
      'productName': await _getProductNameById(uid, _selectedProductId!),
      'quantity': qty,
      'timestamp': Timestamp.now(),
    });

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('成功'),
        content: const Text('銷貨完成！'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('確定'),
          ),
        ],
      ),
    );

    // ✅ 銷貨後重置 UI 狀態
    setState(() {
      _selectedProductId = null;
      _quantityController.clear();
      _currentStock = null;
      _shortageMsg = null;
      _bom.clear();
      _materialStockMap.clear();
    });
  }

  Future<String> _getProductNameById(String uid, String productId) async {
    final doc = await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('products').doc(productId).get();
    return (doc.data() ?? const {})['name'] ?? '';
  }

  // 🔽 以下維持原樣（UI）
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('銷貨作業'),
        backgroundColor: _bgTop,
        elevation: 0,
        foregroundColor: Colors.black87,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionCard(
                  child: FutureBuilder<QuerySnapshot>(
                    future: uid != null
                        ? FirebaseFirestore.instance
                            .collection('users').doc(uid)
                            .collection('products').get()
                        : Future.value(null),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ));
                      }
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return const Text('⚠ 沒有商品可選，請先新增商品主檔');
                      }
                      final products = snapshot.data!.docs;
                      return DropdownButtonFormField<String>(
                        value: _selectedProductId,
                        isExpanded: true,
                        decoration: _inputDeco('選擇商品'),
                        items: products.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return DropdownMenuItem(
                            value: doc.id,
                            child: Text('${doc.id} - ${data['name'] ?? '未命名'}'),
                          );
                        }).toList(),
                        onChanged: (val) async {
                          setState(() {
                            _selectedProductId = val;
                            _quantityController.clear();
                            _currentStock = null;
                            _shortageMsg = null;
                            _bom = [];
                            _materialStockMap = {};
                          });
                          await _fetchStock();
                          await _fetchProductBOMAndMaterialStocks();
                        },
                      );
                    },
                  ),
                ),
                if (_currentStock != null) ...[
                  const SizedBox(height: 8),
                  _infoPill('目前商品可用庫存（今日）：$_currentStock'),
                ],
                const SizedBox(height: 12),
                _sectionCard(
                  child: TextField(
                    controller: _quantityController,
                    keyboardType: TextInputType.number,
                    decoration: _inputDeco('銷貨數量'),
                  ),
                ),
                if (_shortageMsg != null) ...[
                  const SizedBox(height: 8),
                  _callout(_shortageMsg!),
                ],
                const SizedBox(height: 12),
                if (_selectedProductId != null) ...[
                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('BOM清單：', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        if (_loadingMaterials)
                          const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        else if (_bom.isEmpty)
                          const Text('（尚無 BOM 或未載入）')
                        else
                          ..._bom.map((m) {
                            final code = m['materialCode'] ?? m['code'];
                            final name = m['materialName'] ?? m['name'] ?? '';
                            final qty = m['quantity'] ?? 1;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('$code - $name x $qty'),
                            );
                          }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _sectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('目前原物料可用數量：',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            if (_loadingMaterials) ...[
                              const SizedBox(width: 8),
                              const SizedBox(
                                height: 16, width: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_bom.isEmpty && !_loadingMaterials)
                          const Text('（尚無 BOM 或未載入）')
                        else if (_bom.isNotEmpty)
                          ..._bom.map((m) {
                            final code = m['materialCode'] ?? m['code'];
                            final name = m['materialName'] ?? m['name'] ?? '';
                            final stockQty = _materialStockMap[code] ?? 0;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('$code - $name：庫存可用 $stockQty'),
                            );
                          }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _confirmSale,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                    ),
                    child: const Text('確認銷貨', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String label) {
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _accent, width: 1.6),
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: _cardBorder),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardBg1, _cardBg2],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x145A6CEA),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _infoPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _accent.withOpacity(0.08),
        border: Border.all(color: _accent.withOpacity(0.35)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: TextStyle(color: _accent, fontWeight: FontWeight.w600)),
    );
  }

  Widget _callout(String msg) {
    final bool isError = msg.startsWith('❌');
    final Color c = isError ? Colors.red : Colors.orange;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.withOpacity(0.08),
        border: Border.all(color: c.withOpacity(0.35)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        msg,
        style: TextStyle(color: c, fontWeight: FontWeight.w600, height: 1.35),
      ),
    );
  }
}