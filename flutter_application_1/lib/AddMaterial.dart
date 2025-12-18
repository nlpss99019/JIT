import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddMaterialPage extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? data;
  const AddMaterialPage({super.key, this.docId, this.data});

  @override
  State<AddMaterialPage> createState() => _AddMaterialPageState();
}

class _AddMaterialPageState extends State<AddMaterialPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);

  // 🔹 固定好的分類碼清單（寫死）
  static const List<Map<String, String>> _materialCategories = [
    {'code': 'MT', 'name': '麵包／主食類'},
    {'code': 'EG', 'name': '蛋類'},
    {'code': 'MK', 'name': '肉類／蛋白類'},
    {'code': 'VG', 'name': '蔬菜類'},
    {'code': 'SC', 'name': '醬料類'},
    {'code': 'SP', 'name': '調味料／香料類'},
    {'code': 'DP', 'name': '飲料／奶製品類'},
    {'code': 'PK', 'name': '包材／耗材類'},
    {'code': 'FR', 'name': '冷凍／加工食材類'},
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _factoryController = TextEditingController();
  final _unitBigController = TextEditingController();
  final _unitSmallController = TextEditingController();
  final _unitCountController = TextEditingController();
  final _safeStockController = TextEditingController();
  final _noteController = TextEditingController();

  String? _code; // 料號：例如 EG-01
  String? _selectedCategoryCode; // 分類碼：EG / MT / ...
  int? _itemIndex; // 品項流水號（分類內）

  // 🔹 供應商清單（用來做下拉選單）
  List<String> _suppliers = [];

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    if (widget.data != null) {
      final data = widget.data!;

      // 兼容舊資料：優先用 materialCode，沒有再用 code
      _code = (data['materialCode'] ?? data['code'])?.toString();

      _selectedCategoryCode = data['categoryCode']?.toString();
      if (data['itemIndex'] is int) {
        _itemIndex = data['itemIndex'] as int;
      }

      // 如果沒有存 categoryCode / itemIndex，就試著從 code 解析（EG-01）
      if ((_selectedCategoryCode == null || _itemIndex == null) &&
          _code != null &&
          _code!.contains('-')) {
        final parts = _code!.split('-');
        if (parts.length >= 2) {
          _selectedCategoryCode ??= parts[0];
          final idx = int.tryParse(parts[1]);
          if (idx != null) _itemIndex = idx;
        }
      }

      _nameController.text = (data['name'] ?? '').toString();
      _factoryController.text = (data['factory'] ?? '').toString();
      _unitBigController.text =
          (data['unitBig'] ?? data['unit'] ?? '').toString();
      _unitSmallController.text = (data['unitSmall'] ?? '').toString();
      _unitCountController.text =
          '${data['unitCount'] ?? data['quantity'] ?? ''}';
      _safeStockController.text = '${data['safeStock'] ?? ''}';
      _noteController.text = (data['note'] ?? '').toString();
    }

    _loadSuppliers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _factoryController.dispose();
    _unitBigController.dispose();
    _unitSmallController.dispose();
    _unitCountController.dispose();
    _safeStockController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // 🔹 從 materials 把已有的供應商抓出來當下拉選單
  Future<void> _loadSuppliers() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final col = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials');

    final snapshot =
        await col.where('factory', isNotEqualTo: '').get();

    final set = <String>{};
    for (final doc in snapshot.docs) {
      final f = (doc['factory'] ?? '').toString().trim();
      if (f.isNotEmpty) set.add(f);
    }

    final list = set.toList()..sort();

    if (!mounted) return;
    setState(() {
      _suppliers = list;
    });
  }

  InputDecoration _dec(String label, {String? hint, bool dense = false}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      isDense: dense,
      contentPadding:
          EdgeInsets.symmetric(horizontal: 14, vertical: dense ? 10 : 12),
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

  /// 重新組合料號字串：分類碼 + 品項碼(兩位數)
  void _refreshCodeString() {
    if (_selectedCategoryCode == null || _itemIndex == null) return;
    final itemCode = _itemIndex!.toString().padLeft(2, '0'); // 01, 02...
    _code = '$_selectedCategoryCode-$itemCode';
  }

  /// 查這個分類目前最大的 code / itemIndex，產生下一個 index
  Future<void> _ensureItemIndex() async {
    if (_itemIndex != null) return;
    if (_selectedCategoryCode == null) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final col = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials');

    final snapshot = await col
        .where('categoryCode', isEqualTo: _selectedCategoryCode)
        .orderBy('code', descending: true)
        .limit(1)
        .get();

    int nextIndex = 1;

    if (snapshot.docs.isNotEmpty) {
      final docData =
          snapshot.docs.first.data() as Map<String, dynamic>;

      int currentMax = 0;

      // 1️⃣ 優先用 itemIndex（新資料會有）
      final rawIndex = docData['itemIndex'];
      if (rawIndex is int) {
        currentMax = rawIndex;
      } else {
        // 2️⃣ 舊資料沒有 itemIndex，就從 code / materialCode 解析
        final lastCode =
            (docData['code'] ?? docData['materialCode'] ?? '').toString();
        if (lastCode.contains('-')) {
          final parts = lastCode.split('-');
          if (parts.length >= 2) {
            currentMax = int.tryParse(parts[1]) ?? 0;
          }
        }
      }

      nextIndex = currentMax + 1;
    }

    _itemIndex = nextIndex;
  }

  Future<void> _saveMaterial() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請先選擇原物料分類')),
      );
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _isLoading = true);

    // 先確保有 itemIndex，再組料號
    await _ensureItemIndex();
    _refreshCodeString();

    final data = {
      // 料號相關（新規則）
      'code': _code, // EG-01 這種格式
      'materialCode': _code,
      'categoryCode': _selectedCategoryCode,
      'itemIndex': _itemIndex,

      // 原本就有的欄位
      'name': _nameController.text.trim(),
      'factory': _factoryController.text.trim(),
      'unitBig': _unitBigController.text.trim(),
      'unitSmall': _unitSmallController.text.trim(),
      'unitCount': int.tryParse(_unitCountController.text.trim()) ?? 0,
      'safeStock': int.tryParse(_safeStockController.text.trim()) ?? 0,
      'note': _noteController.text.trim(),
    };

    final col = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials');

    if (widget.docId != null) {
      await col.doc(widget.docId).update(data);
    } else {
      await col.add(data);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.docId != null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title: Text(
          isEdit ? '編輯原物料' : '新增原物料主檔資料',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              decoration: _cardBox,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 料號顯示（只讀）
                  if (_code != null) ...[
                    const Text(
                      '原物料編號',
                      style: TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F5FB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE3EAF7)),
                      ),
                      child: Text(
                        _code!,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 🔹 分類下拉
                  DropdownButtonFormField<String>(
                    value: _selectedCategoryCode,
                    decoration: _dec('原物料分類'),
                    items: _materialCategories
                        .map(
                          (cat) => DropdownMenuItem<String>(
                            value: cat['code'],
                            child: Text(
                                '${cat['code']} · ${cat['name'] ?? ''}'),
                          ),
                        )
                        .toList(),
                    onChanged: isEdit
                        ? null // 編輯模式不改分類，避免料號亂掉
                        : (value) async {
                            setState(() {
                              _selectedCategoryCode = value;
                              _itemIndex = null;
                              _code = null;
                            });

                            if (value != null) {
                              await _ensureItemIndex();
                              setState(() {
                                _refreshCodeString();
                              });
                            }
                          },
                    validator: (v) =>
                        v == null ? '請選擇原物料分類' : null,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _nameController,
                    decoration: _dec('原物料名稱'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty)
                            ? '請輸入原物料名稱'
                            : null,
                  ),
                  const SizedBox(height: 12),

                  // 🔹 供應商（單一欄位：可輸入＋右側下拉）
                  TextFormField(
                    controller: _factoryController,
                    decoration: _dec('供應商').copyWith(
                      suffixIcon: _suppliers.isEmpty
                          ? null
                          : PopupMenuButton<String>(
                              icon: const Icon(Icons.arrow_drop_down),
                              onSelected: (value) {
                                setState(() {
                                  _factoryController.text = value;
                                });
                              },
                              itemBuilder: (context) {
                                return _suppliers
                                    .map(
                                      (s) => PopupMenuItem<String>(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList();
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text('單位換算',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text(
                        '1',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _unitBigController,
                          decoration:
                              _dec('大單位（條／包／瓶…）', dense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('＝'),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 70,
                        child: TextFormField(
                          controller: _unitCountController,
                          decoration: _dec('份量', dense: true),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 80,
                        child: TextFormField(
                          controller: _unitSmallController,
                          decoration:
                              _dec('小單位', hint: '片／份…', dense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _safeStockController,
                    decoration: _dec('⚠️ 安全庫存（小單位）'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _noteController,
                    decoration: _dec('備註'),
                    minLines: 2,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _saveMaterial,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            vertical: 14),
                        shape: const StadiumBorder(),
                        elevation: 0,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              '儲存',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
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
