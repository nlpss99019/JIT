import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class EditStockPage extends StatefulWidget {
  final String stockId;
  final String code;
  final String name;
  final int amount;
  final String unitBig;
  final String? unitSmall;
  final num? unitCount;
  final DateTime dateIn;
  final DateTime dateExp;
  final String note;

  const EditStockPage({
    Key? key,
    required this.stockId,
    required this.code,
    required this.name,
    required this.amount,
    required this.unitBig,
    this.unitSmall,
    this.unitCount,
    required this.dateIn,
    required this.dateExp,
    required this.note,
  }) : super(key: key);

  @override
  State<EditStockPage> createState() => _EditStockPageState();
}

class _EditStockPageState extends State<EditStockPage> {
  late DateTime _selectedDateIn;
  late DateTime _selectedDateExp;
  late TextEditingController _noteController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedDateIn = widget.dateIn;
    _selectedDateExp = widget.dateExp;
    _noteController = TextEditingController(text: widget.note);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _updateStock() async {
    if (_selectedDateExp.isBefore(_selectedDateIn)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('⚠️ 有效日期不可早於進貨日期')),
      );
      return;
    }

    setState(() => _saving = true);
    final uid = FirebaseAuth.instance.currentUser!.uid;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('stock')
        .doc(widget.stockId)
        .update({
      'date_in': Timestamp.fromDate(_selectedDateIn),
      'date_exp': Timestamp.fromDate(_selectedDateExp),
      'note': _noteController.text,
    });

    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('✅ 更新成功')));
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = const TextStyle(fontSize: 15);

    return Scaffold(
      appBar: AppBar(
        title: const Text('編輯庫存'),
        backgroundColor: const Color(0xFFE8EEF6),
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF9FAFB),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: ListView(
          children: [
            // 📦 基本資料（唯讀）
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFE1E8F5)),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('原物料編號：${widget.code}', style: textStyle),
                  Text('原物料名稱：${widget.name}', style: textStyle),
                  const SizedBox(height: 4),
                  Text('進貨數量：${widget.amount} ${widget.unitBig}', style: textStyle),
                  if (widget.unitSmall != null && widget.unitSmall!.isNotEmpty)
                    Text(
                      '換算：1 ${widget.unitBig} = ${widget.unitCount ?? 1} ${widget.unitSmall}',
                      style: const TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 📅 可編輯日期
            ListTile(
              title: const Text('進貨日期'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_selectedDateIn)),
              trailing: IconButton(
                icon: const Icon(Icons.calendar_today),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDateIn,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _selectedDateIn = picked);
                },
              ),
            ),
            ListTile(
              title: const Text('有效日期'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_selectedDateExp)),
              trailing: IconButton(
                icon: const Icon(Icons.calendar_today),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDateExp,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _selectedDateExp = picked);
                },
              ),
            ),

            // 📝 備註欄
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: '備註',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 24),

            // 💾 儲存按鈕
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saving ? null : _updateStock,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save),
                label: const Text('儲存'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}