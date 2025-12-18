import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddProductPage extends StatefulWidget {
  const AddProductPage({super.key});

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);

  // 商品分類碼選單（固定表）
  static const Map<String, String> _productCategories = {
    'TP': 'TP 吐司類 Toast',
    'HB': 'HB 漢堡 / 總匯 Burgers',
    'DB': 'DB 蛋餅 / 抓餅類',
    'RC': 'RC 主食類（飯 / 麵）',
    'SN': 'SN 點心 / 小食 Snack',
    'DK': 'DK 飲料 Drink',
    'ST': 'ST 套餐 Set',
  };

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();

  String? _selectedCategoryCode; // TP / HB / ...
  String _nextCode = '請先選擇商品分類';
  bool _loadingCode = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  InputDecoration _dec(String label, {String? hint, bool dense = false}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      isDense: dense,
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

  InputDecoration _decDisabled(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: const Color(0xFFF2F5FB),
      suffixIcon: const Icon(Icons.lock_outline),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cardBorder),
      ),
    );
  }

  BoxDecoration get _cardBox => BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardTop, _cardBottom],
        ),
        border: Border.all(color: _cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      );

  /// ✅ 依分類碼（TP / HB / ...）去掃描全部 products 裡符合「TP-xx」的 code，
  ///    找出最大流水號，再 +1 產生下一個編號。
  Future<void> _updateNextCodeForCategory(String categoryCode) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _loadingCode = true;
      _nextCode = '計算中...';
    });

    final col = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products');

    final snap = await col.get();

    int maxIndex = 0;
    final prefix = '$categoryCode-'; // 例如 "TP-"

    for (final doc in snap.docs) {
      final data = doc.data();
      final code = (data['code'] ?? '').toString(); // 例如 TP-01

      if (!code.startsWith(prefix)) continue;

      final parts = code.split('-');
      if (parts.length < 2) continue;

      final idx = int.tryParse(parts[1]) ?? 0;
      if (idx > maxIndex) maxIndex = idx;
    }

    final nextIndex = maxIndex + 1;
    final nextCode =
        '$categoryCode-${nextIndex.toString().padLeft(2, '0')}'; // TP-01 / TP-02...

    if (!mounted) return;
    setState(() {
      _nextCode = nextCode;
      _loadingCode = false;
    });
  }

  Future<void> _addProduct() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請先選擇商品分類碼')),
      );
      return;
    }

    if (_nextCode.isEmpty ||
        _nextCode == '請先選擇商品分類' ||
        _nextCode == '計算中...') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('商品編號尚未產生，請重新選擇商品分類')),
      );
      return;
    }

    setState(() => _saving = true);

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final col = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products');

    await col.doc(_nextCode).set({
      'code': _nextCode,                 // TP-01
      'categoryCode': _selectedCategoryCode, // TP / HB ...
      'name': _nameController.text.trim(),
      'price': double.tryParse(_priceController.text.trim()) ?? 0.0,
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title:
            const Text('新增商品主檔資料', style: TextStyle(fontWeight: FontWeight.w600)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE6EBF4)),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_bgTop, _bgBottom],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Form(
            key: _formKey,
            child: Container(
              decoration: _cardBox,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ① 商品分類碼下拉
                  DropdownButtonFormField<String>(
                    value: _selectedCategoryCode,
                    decoration: _dec('商品分類碼'),
                    isExpanded: true,
                    items: _productCategories.entries
                        .map(
                          (e) => DropdownMenuItem<String>(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      setState(() => _selectedCategoryCode = val);
                      _updateNextCodeForCategory(val); // 重新計算該分類的下一個編號
                    },
                    validator: (v) =>
                        v == null ? '請選擇商品分類碼' : null,
                  ),
                  const SizedBox(height: 12),

                  // ② 商品編號（唯讀顯示）
                  Text('商品編號',
                      style: TextStyle(
                          fontSize: 13, color: Colors.grey.shade700)),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F5FB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE3EAF7)),
                    ),
                    child: _loadingCode
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 8),
                              Text('計算中...'),
                            ],
                          )
                        : Text(
                            _nextCode,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),

                  // ③ 商品名稱
                  TextFormField(
                    controller: _nameController,
                    decoration: _dec('商品名稱'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? '請輸入商品名稱' : null,
                  ),
                  const SizedBox(height: 12),

                  // ④ 價格
                  TextFormField(
                    controller: _priceController,
                    decoration: _dec('價格'),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d+\.?\d{0,2}')),
                    ],
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return '請輸入價格';
                      final n = double.tryParse(v);
                      if (n == null) return '價格格式不正確';
                      if (n < 0) return '價格不可為負數';
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // ⑤ 新增按鈕
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _addProduct,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding:
                            const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                        elevation: 0,
                      ),
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(
                              '新增',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
