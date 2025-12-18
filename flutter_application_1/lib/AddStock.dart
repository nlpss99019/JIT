import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddStockPage extends StatefulWidget {
  const AddStockPage({Key? key}) : super(key: key);

  @override
  State<AddStockPage> createState() => _AddStockPageState();
}

const Color _bgTop = Color(0xFFE8EEF6);
const Color _bgBottom = Color(0xFFF9FAFB);
const Color _cardTop = Color(0xFFFFFFFF);
const Color _cardBottom = Color(0xFFFAFAFC);
const Color _cardBorder = Color(0xFFE1E8F5);
const Color _accent = Color(0xFF3B82F6);
const double _radius = 20;

class _AddStockPageState extends State<AddStockPage> {
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _unitController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  String? _selectedMaterialId;
  String? _selectedMaterialCode;
  String? _selectedName;
  num _unitCount = 1;
  DateTime? _dateIn;
  DateTime? _dateExp;

  List<Map<String, dynamic>> _materials = [];

  @override
  void initState() {
    super.initState();
    _fetchMaterials();
  }

  Future<void> _fetchMaterials() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials')
        .get();

    List<Map<String, dynamic>> fetched = snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'code': data['code'] ?? '',
        'name': data['name'] ?? '',
        'unitBig': data['unitBig'] ?? data['unit'] ?? '',
        'unitSmall': data['unitSmall'] ?? '',
        'unitCount': data['unitCount'] ?? 1,
      };
    }).toList();

    fetched.sort((a, b) {
      final numA =
          int.tryParse(a['code'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      final numB =
          int.tryParse(b['code'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      return numA.compareTo(numB);
    });

    setState(() {
      _materials = fetched;
    });
  }

  void _onMaterialChanged(String? value) {
    final material = _materials.firstWhere((m) => m['id'] == value);
    setState(() {
      _selectedMaterialId = value;
      _selectedMaterialCode = material['code'];
      _selectedName = material['name'];
      _unitController.text = material['unitBig'] ?? '';
      _unitCount = material['unitCount'] ?? 1;
    });
  }

  Future<void> _selectDate(BuildContext context, bool isInDate) async {
    DateTime now = DateTime.now();
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      setState(() {
        if (isInDate) {
          _dateIn = picked;
        } else {
          _dateExp = picked;
        }
      });
    }
  }

  Future<void> _saveStock() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    if (_selectedMaterialId == null ||
        _qtyController.text.isEmpty ||
        _unitController.text.isEmpty ||
        _dateIn == null ||
        _dateExp == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請填寫所有必填欄位')),
      );
      return;
    }

    final amount = int.tryParse(_qtyController.text.trim()) ?? 0;
    final total = amount * _unitCount;

    // === 寫入 stock ===
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('stock')
        .add({
      'materialId': _selectedMaterialId,
      'materialCode': _selectedMaterialCode,
      'materialName': _selectedName,
      'amount': amount,
      'unitBig': _unitController.text,
      'unitSmall': _materials
          .firstWhere((m) => m['id'] == _selectedMaterialId,orElse: () => {},)['unitSmall'],
      'unitCount': _unitCount,
      'remainingTotal': total,
      'date_in': Timestamp.fromDate(_dateIn!),
      'date_exp': Timestamp.fromDate(_dateExp!),
      'note': _noteController.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    // === 寫入 purchases（採購紀錄） ===
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('purchases')
        .add({
      'materialId': _selectedMaterialId,
      'materialCode': _selectedMaterialCode,
      'materialName': _selectedName,
      'amount': amount,
      'unitBig': _unitController.text,
      'unitSmall': _materials
          .firstWhere((m) => m['id'] == _selectedMaterialId,orElse: () => {},)['unitSmall'],
      'unitCount': _unitCount,
      'remainingTotal': total,
      'date_in': Timestamp.fromDate(_dateIn!),
      'date_exp': Timestamp.fromDate(_dateExp!),
      'note': _noteController.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('儲存成功')),
    );
    Navigator.pop(context);
  }

  InputDecoration _inputDecoration(String label) => InputDecoration(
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
    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('進貨'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                  decoration: _inputDecoration('原物料名稱'),
                  value: _selectedMaterialId,
                  items: _materials
                      .map((m) => DropdownMenuItem<String>(
                            value: m['id'],
                            child: Text('${m['code']} - ${m['name']}'),
                          ))
                      .toList(),
                  onChanged: _onMaterialChanged,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _qtyController,
                  keyboardType: TextInputType.number,
                  decoration: _inputDecoration('進貨數量（大單位）'),
                ),
                const SizedBox(height: 8),
                Text(
                  '每${_unitController.text.isNotEmpty ? _unitController.text : '單位'} = $_unitCount 小單位',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 16),
AbsorbPointer(
  absorbing: true, // ✅ 禁止點擊但保留樣式
  child: TextField(
    controller: _unitController,
    style: const TextStyle(color: Colors.black87), // ✅ 改成跟其他欄位同色
    decoration: _inputDecoration('單位（自動帶入）').copyWith(
      fillColor: Colors.white, // ✅ 維持一致背景
      hintText: '自動帶入單位', // ✅ 補充提示
      hintStyle: const TextStyle(color: Colors.black45),
      labelStyle: const TextStyle(color: Colors.black87),
    ),
  ),
),

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        readOnly: true,
                        controller: TextEditingController(
                          text: _dateIn != null
                              ? _dateIn!.toString().substring(0, 10)
                              : '',
                        ),
                        decoration: _inputDecoration('進貨日期'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.calendar_today),
                      onPressed: () => _selectDate(context, true),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        readOnly: true,
                        controller: TextEditingController(
                          text: _dateExp != null
                              ? _dateExp!.toString().substring(0, 10)
                              : '',
                        ),
                        decoration: _inputDecoration('有效日期'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.calendar_today),
                      onPressed: () => _selectDate(context, false),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _noteController,
                  decoration: _inputDecoration('備註（選填）'),
                  maxLines: 2,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saveStock,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    child: const Text(
                      '儲存',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
