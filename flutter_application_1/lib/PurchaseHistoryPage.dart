import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class PurchaseHistoryPage extends StatefulWidget {
  const PurchaseHistoryPage({super.key});

  @override
  State<PurchaseHistoryPage> createState() => _PurchaseHistoryPageState();
}

class _PurchaseHistoryPageState extends State<PurchaseHistoryPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  final _uid = FirebaseAuth.instance.currentUser!.uid;

  DateTimeRange? _dateRange;

  String? _selectedMaterialId;
  List<Map<String, dynamic>> _materials = [];

  @override
  void initState() {
    super.initState();
    _fetchMaterials();
  }


  Future<void> _fetchMaterials() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('materials')
        .get();

    final list = snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'code': data['code'] ?? '',
        'name': data['name'] ?? '',
      };
    }).toList();

    list.sort((a, b) {
      final numA =
          int.tryParse(a['code'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ??
              0;
      final numB =
          int.tryParse(b['code'].toString().replaceAll(RegExp(r'[^0-9]'), '')) ??
              0;
      return numA.compareTo(numB);
    });

    setState(() => _materials = list);
  }

  Future<List<Map<String, dynamic>>> _fetchPurchases() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('purchases')
        .orderBy('createdAt', descending: true)
        .get();

    final data = snapshot.docs.map((d) => d.data()).toList();

    return data.where((item) {

      if (_selectedMaterialId != null && _selectedMaterialId!.isNotEmpty) {
        final materialId = (item['materialId'] ?? '').toString();
        if (materialId != _selectedMaterialId) return false;
      }


      if (_dateRange != null) {
        final ts = item['date_in'];
        if (ts is Timestamp) {
          final date = ts.toDate();
          final startOk = date.isAfter(_dateRange!.start);
          final endOk = date.isBefore(_dateRange!.end.add(const Duration(days: 1)));
          return startOk && endOk;
        }
      }

      return true;
    }).toList();
  }


  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _dateRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
    );
    if (picked != null) setState(() => _dateRange = picked);
  }

  InputDecoration _dropdownDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
        title: const Text('採購紀錄'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range),
            onPressed: _selectDateRange,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: DropdownButtonFormField<String?>(
              decoration: _dropdownDecoration('選擇原物料以查看採購紀錄'),
              isExpanded: true,
              value: _selectedMaterialId,
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('全部原物料'),
                ),
                ..._materials.map((m) => DropdownMenuItem<String?>(
                      value: m['id'] as String,
                      child: Text('${m['code']} - ${m['name']}'),
                    )),
              ],
              onChanged: (v) => setState(() => _selectedMaterialId = v),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _fetchPurchases(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snapshot.data!;
                if (list.isEmpty) {
                  return const Center(child: Text('沒有符合條件的紀錄'));
                }

                final fmt = DateFormat('yyyy/MM/dd');
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final item = list[i];
                    final dateIn = (item['date_in'] as Timestamp?)?.toDate();
                    final dateExp = (item['date_exp'] as Timestamp?)?.toDate();
                    final amount = item['amount'] ?? 0;
                    final unit = (item['unit'] ?? item['unitBig'] ?? '').toString();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_cardTop, _cardBottom],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        borderRadius: BorderRadius.circular(_radius),
                        border: Border.all(color: _cardBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x145A6CEA),
                            blurRadius: 10,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item['materialCode']} - ${item['materialName']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          //Text('數量：${item['amount']} ${item['unit']}'),
                          

                          Text('數量：$amount${unit.isNotEmpty ? ' $unit' : ''}'),

                          Text('進貨日期：${dateIn != null ? fmt.format(dateIn) : '-'}'),
                          Text('有效日期：${dateExp != null ? fmt.format(dateExp) : '-'}'),
                          if ((item['note'] ?? '').toString().isNotEmpty)
                            Text('備註：${item['note']}'),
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
}