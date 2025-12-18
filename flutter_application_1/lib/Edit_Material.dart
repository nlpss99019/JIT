import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EditMaterialPage extends StatefulWidget {
  final String docId;
  final Map<String, dynamic> data;

  const EditMaterialPage({super.key, required this.docId, required this.data});

  @override
  State<EditMaterialPage> createState() => _EditMaterialPageState();
}

class _EditMaterialPageState extends State<EditMaterialPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _factoryController;
  late final TextEditingController _unitBigController;
  late final TextEditingController _unitSmallController;
  late final TextEditingController _unitCountController;
  late final TextEditingController _safeStockController;
  late final TextEditingController _noteController;

  bool _saving = false;

  // 🔹 供應商清單（做下拉）
  List<String> _suppliers = [];

  @override
  void initState() {
    super.initState();
    _codeController =
        TextEditingController(text: (widget.data['code'] ?? '').toString());
    _nameController =
        TextEditingController(text: (widget.data['name'] ?? '').toString());
    _factoryController =
        TextEditingController(text: (widget.data['factory'] ?? '').toString());
    _unitBigController = TextEditingController(
        text: (widget.data['unitBig'] ?? widget.data['unit'] ?? '').toString());
    _unitSmallController =
        TextEditingController(text: (widget.data['unitSmall'] ?? '').toString());
    _unitCountController = TextEditingController(
        text: '${widget.data['unitCount'] ?? widget.data['quantity'] ?? ''}');
    _safeStockController =
        TextEditingController(text: '${widget.data['safeStock'] ?? ''}');
    _noteController =
        TextEditingController(text: (widget.data['note'] ?? '').toString());

    _loadSuppliers();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _factoryController.dispose();
    _unitBigController.dispose();
    _unitSmallController.dispose();
    _unitCountController.dispose();
    _safeStockController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // 🔹 從 materials 抓出所有有填過的供應商，做成下拉清單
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

    // 若目前這筆的供應商不在清單裡，幫忙塞進去避免選單少一個
    final current = _factoryController.text.trim();
    if (current.isNotEmpty && !list.contains(current)) {
      list.insert(0, current);
    }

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

  InputDecoration _decDisabled(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: const Color(0xFFF2F5FB),
      suffixIcon: const Icon(Icons.lock_outline),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _saving = true);

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials')
        .doc(widget.docId)
        .update({
      'factory': _factoryController.text.trim(),
      'unitBig': _unitBigController.text.trim(),
      'unitSmall': _unitSmallController.text.trim(),
      'unitCount': int.tryParse(_unitCountController.text.trim()) ?? 0,
      'safeStock': int.tryParse(_safeStockController.text.trim()) ?? 0,
      'note': _noteController.text.trim(),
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
            const Text('編輯原物料主檔資料', style: TextStyle(fontWeight: FontWeight.w600)),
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
                  TextFormField(
                    controller: _codeController,
                    enabled: false,
                    decoration: _decDisabled('原物料編號'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _nameController,
                    enabled: false,
                    decoration: _decDisabled('原物料名稱'),
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),

                  // 🔹 供應商：單欄位 + 右側下拉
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
                      const Text('1',
                          style: TextStyle(fontWeight: FontWeight.bold)),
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
                      onPressed: _saving ? null : _save,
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
                          : const Text('儲存',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600)),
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
