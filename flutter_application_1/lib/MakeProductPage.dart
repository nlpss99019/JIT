import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MakeProductPage extends StatefulWidget {
  const MakeProductPage({Key? key}) : super(key: key);

  @override
  State<MakeProductPage> createState() => _MakeProductPageState();
}

const Color _bgTop = Color(0xFFE8EEF6);
const Color _bgBottom = Color(0xFFF9FAFB);
const Color _cardTop = Color(0xFFFFFFFF);
const Color _cardBottom = Color(0xFFFAFAFC);
const Color _cardBorder = Color(0xFFE1E8F5);
const Color _accent = Color(0xFF3B82F6);
const double _radius = 20;

class _MakeProductPageState extends State<MakeProductPage> {
  String? _selectedProductId;
  Map<String, dynamic>? _selectedProduct;
  List<Map<String, dynamic>> _bom = [];
  final TextEditingController _qtyController = TextEditingController(text: '1');
  Map<String, int> _stockMap = {};
  String _message = "";

  @override
  void initState() {
    super.initState();
    _fetchAllStock();
  }

  Future<void> _fetchAllStock() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final stockSnap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('stock')
        .get();

    final now = DateTime.now();
    final nowDate = DateTime(now.year, now.month, now.day);
    final Map<String, int> temp = {};

    for (var doc in stockSnap.docs) {
      final data = doc.data();
      if (data['materialCode'] == null) continue;
      final code = data['materialCode'];
      final exp = (data['date_exp'] as Timestamp?)?.toDate();
      if (exp == null) continue;

      final expDateOnly = DateTime(exp.year, exp.month, exp.day);
      if (expDateOnly.isBefore(nowDate)) continue;

      final int remaining = (data['remainingTotal'] as num?)?.toInt() ?? 0;
      if (remaining <= 0) continue;

      temp[code] = (temp[code] ?? 0) + remaining;
    }

    setState(() {
      _stockMap = temp;
    });
  }

  Future<List<Map<String, dynamic>>> _fetchProducts() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .get();
    return snap.docs.map((e) {
      final data = e.data();
      data['docId'] = e.id;
      return data;
    }).toList();
  }

  Future<void> _fetchProductBOM(String docId) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final productSnap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(docId)
        .get();
    final data = productSnap.data();
    setState(() {
      _selectedProduct = data;
      _bom = List<Map<String, dynamic>>.from(data?['materials'] ?? []);
    });
  }

  // ✅ 改成同時紀錄 make_product_log
  Future<void> _makeProduct() async {
    if (_selectedProduct == null) return;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final makeQty = int.tryParse(_qtyController.text) ?? 1;

    // 先檢查庫存不足的原料
    final shortages = <String>[];
    for (var m in _bom) {
      final code = m['materialCode'] ?? m['code'];
      final need = (m['quantity'] ?? 1) * makeQty;
      final cur = _stockMap[code] ?? 0;
      if (cur < need) {
        shortages.add(m['materialName'] ?? m['name'] ?? code);
      }
    }

    if (shortages.isNotEmpty) {
      setState(() {
        _message = "原料【${shortages.join('、')}】庫存不足";
      });
      return;
    }

    // 再檢查有效期限內的可用庫存
    final expireShortages = <String>[];
    for (var m in _bom) {
      final code = m['materialCode'] ?? m['code'];
      final need = (m['quantity'] ?? 1) * makeQty;
      int remainNeed = need;

      final stockQuery = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('stock')
          .where('materialCode', isEqualTo: code)
          .orderBy('date_exp')
          .get();

      final now = DateTime.now();
      final nowDate = DateTime(now.year, now.month, now.day);

      for (var stockDoc in stockQuery.docs) {
        final stock = stockDoc.data();
        final exp = (stock['date_exp'] as Timestamp?)?.toDate();
        if (exp == null) continue;

        final expDateOnly = DateTime(exp.year, exp.month, exp.day);
        if (expDateOnly.isBefore(nowDate)) continue;

        int remaining = (stock['remainingTotal'] as num?)?.toInt() ?? 0;
        if (remaining <= 0) continue;

        final int deduct = remaining >= remainNeed ? remainNeed : remaining;
        final int newRemaining = remaining - deduct;

        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('stock')
            .doc(stockDoc.id)
            .update({'remainingTotal': newRemaining});

        remainNeed -= deduct;
        if (remainNeed <= 0) break;
      }

      if (remainNeed > 0) {
        expireShortages.add(m['materialName'] ?? m['name'] ?? code);
      }
    }

    if (expireShortages.isNotEmpty) {
      setState(() {
        _message = "原料【${expireShortages.join('、')}】可用庫存不足（有效期限內）";
      });
      return;
    }

    // ✅ 原本商品生產紀錄（保留）
    final now = DateTime.now();
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('product_stock')
        .add({
      'productCode': _selectedProduct?['code'],
      'productName': _selectedProduct?['name'],
      'amount': makeQty,
      'producedAt': now,
    });

    // ✅ 新增 make_product_log（專用歷史製作紀錄）
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('make_product_log')
        .add({
      'productCode': _selectedProduct?['code'],
      'productName': _selectedProduct?['name'],
      'amount': makeQty,
      'producedAt': now,
    });

    await _fetchAllStock();

    setState(() {
      _message = "✅ 商品製作成功！";
    });
  }

  InputDecoration _inputDec(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _accent, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus(); // ✅ 點空白處自動收鍵盤
      },
      child: Scaffold(
        backgroundColor: _bgBottom,
        appBar: AppBar(
          title: const Text('商品製作'),
          backgroundColor: _bgTop,
          foregroundColor: Colors.black87,
          elevation: 0,
        ),
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _fetchProducts(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final products = snapshot.data!;

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  16 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Container(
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
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          decoration: _inputDec('選擇商品'),
                          value: _selectedProductId,
                          items: products
                              .map<DropdownMenuItem<String>>(
                                (p) => DropdownMenuItem<String>(
                                  value: p['code'] as String,
                                  child: Text(
                                      '${p['code']} - ${p['name'] ?? ''}'),
                                ),
                              )
                              .toList(),
                          onChanged: (val) async {
                            setState(() {
                              _selectedProductId = val;
                              _message = "";
                            });
                            await _fetchProductBOM(val!);
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Text(
                              "製作數量：",
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: TextField(
                                controller: _qtyController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) =>
                                    FocusScope.of(context).unfocus(),
                                decoration: _inputDec('').copyWith(
                                  labelText: null,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed:
                                  (_selectedProduct != null && _bom.isNotEmpty)
                                      ? () async {
                                          FocusScope.of(context).unfocus();
                                          await _makeProduct();
                                        }
                                      : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 22, vertical: 14),
                                shape: const StadiumBorder(),
                              ),
                              child: const Text(
                                "製作",
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        if (_bom.isNotEmpty) ...[
                          const Text(
                            "BOM清單：",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          ..._bom.map((m) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  "${m['materialCode'] ?? m['code']} - ${m['materialName'] ?? m['name']} x ${m['quantity'] ?? 1}",
                                ),
                              )),
                          const SizedBox(height: 16),
                        ],
                        if (_bom.isNotEmpty) ...[
                          const Text(
                            "目前原物料可用數量：",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          ..._bom.map((m) {
                            final code = m['materialCode'] ?? m['code'];
                            final name =
                                m['materialName'] ?? m['name'] ?? '';
                            final stockQty = _stockMap[code] ?? 0;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child:
                                  Text("$code - $name: 庫存可用 $stockQty"),
                            );
                          }),
                        ],
                        const SizedBox(height: 16),
                        if (_message.isNotEmpty)
                          Text(
                            _message,
                            style: TextStyle(
                              color: _message.contains('成功')
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}