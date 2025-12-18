import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'dart:io';

class ExportPurchasePage extends StatefulWidget {
  const ExportPurchasePage({super.key});

  @override
  State<ExportPurchasePage> createState() => _ExportPurchasePageState();
}

class _ExportPurchasePageState extends State<ExportPurchasePage> {
  String? _selectedSupplier;
  List<String> _suppliers = [];
  final _uid = FirebaseAuth.instance.currentUser!.uid;
  Map<String, dynamic> _purchaseData = {};

  // 🎨 即時庫 JIT 統一風格
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  // 🧾 控制器
  final _contactController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _noteController = TextEditingController();

  // 抓供應商清單
  Future<void> _loadSuppliers() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('suppliers')
        .get();

    final names = snapshot.docs.map((d) => d['name'].toString()).toSet().toList();
    setState(() => _suppliers = names);
  }

  // 選擇供應商時自動帶入資料
  Future<void> _loadSupplierInfo(String name) async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('suppliers')
        .where('name', isEqualTo: name)
        .limit(1)
        .get();

    if (snap.docs.isNotEmpty) {
      final data = snap.docs.first.data();
      setState(() {
        _contactController.text = data['contact'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _addressController.text = data['address'] ?? '';
      });
    }
  }

  // 抓對應供應商的原料
  Future<void> _loadForecastData(String supplier) async {
    final forecastSnap = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('forecast_recommendations')
        .get();

    final materialsSnap = await FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('materials')
        .get();

    final nameToFactory = <String, String>{};
    for (var doc in materialsSnap.docs) {
      final data = doc.data();
      nameToFactory[data['name']] = data['factory'] ?? '';
    }

    final filtered = <String, dynamic>{};
    for (var doc in forecastSnap.docs) {
      final data = doc.data();
      final materialName = data['materialName'] ?? '';
      final qty = data['recommendQty'] ?? 0;
      if (nameToFactory[materialName] == supplier) {
        filtered[materialName] = qty;
      }
    }

    setState(() => _purchaseData = filtered);
  }

  // 匯出 PDF（單位欄=unitBig；括號內=unitSmall）
  Future<void> _exportPDF() async {
    final pdf = pw.Document();
    final date = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final fontData = await rootBundle
        .load("assets/fonts/Noto_Sans_TC/NotoSansTC-VariableFont_wght.ttf");
    final ttf = pw.Font.ttf(fontData);

    final supplier = _selectedSupplier ?? '未選擇';
    final contact = _contactController.text.isEmpty ? '未填寫' : _contactController.text;
    final phone = _phoneController.text.isEmpty ? '未填寫' : _phoneController.text;
    final address = _addressController.text.isEmpty ? '未填寫' : _addressController.text;
    final note = _noteController.text.isEmpty ? '無。' : _noteController.text;

    // 讀 materials 取大小單位
// 讀 materials 取大小單位與 unitCount
final materialSnap = await FirebaseFirestore.instance
    .collection('users')
    .doc(_uid)
    .collection('materials')
    .get();

final unitSmallByName = <String, String>{};
final unitBigByName = <String, String>{};
final unitCountByName = <String, double>{};

for (final doc in materialSnap.docs) {
  final m = doc.data();
  final name = (m['name'] ?? '').toString();
  if (name.isEmpty) continue;

  unitSmallByName[name] = (m['unitSmall'] ?? '').toString();
  unitBigByName[name]  = (m['unitBig'] ?? m['unit'] ?? '').toString();

  final uc = m['unitCount'];
  double unitCount;
  if (uc is num) {
    unitCount = uc.toDouble();
  } else {
    unitCount = double.tryParse('$uc') ?? 1;
  }
  if (unitCount <= 0) unitCount = 1; // 安全保底，避免除以 0
  unitCountByName[name] = unitCount;
}

// 建表：數量 = (recommendQty / unitCount).ceil()
final items = _purchaseData.entries.toList();
final tableData = <List<String>>[];

for (int i = 0; i < items.length; i++) {
  final name = items[i].key;
  final qtySmall = (double.tryParse(items[i].value.toString()) ?? 0);

  final unitSmall = unitSmallByName[name] ?? '';
  final unitBig   = unitBigByName[name] ?? '';
  final unitCount = unitCountByName[name] ?? 1;

  final qtyBig = (qtySmall / unitCount).ceil(); // 無條件進位

  tableData.add([
    '${i + 1}.',
    '$name（${qtySmall.toStringAsFixed(0)} $unitSmall）', // 括號顯示小單位
    qtyBig.toString(),                                   // 表格「數量」= 大單位數量(進位後)
    unitBig,                                             // 表格「單位」= 大單位
  ]);
}



    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.DefaultTextStyle(
          style: pw.TextStyle(font: ttf, fontSize: 12),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text('採購建議（$supplier）',
                    style: pw.TextStyle(font: ttf, fontSize: 20, fontWeight: pw.FontWeight.bold)),
              ),
              pw.SizedBox(height: 10),
              pw.Text('日期：$date'),
              pw.SizedBox(height: 10),
              pw.Text('供應商名稱：$supplier'),
              pw.Text('聯絡人：$contact'),
              pw.Text('電話：$phone'),
              pw.Text('地址：$address'),
              pw.SizedBox(height: 20),
              pw.Table.fromTextArray(
                headers: ['項次', '品名（含單位）', '數量', '單位'],
                data: tableData,
                border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.8),
              ),
              pw.SizedBox(height: 10),
              pw.Text('備註：$note'),
            ],
          ),
        ),
      ),
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${supplier}_採購建議_$date.pdf');
    await file.writeAsBytes(await pdf.save());
    await OpenFilex.open(file.path);
  }

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        backgroundColor: _bgTop,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text('輸出採購建議',
            style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 18)),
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
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _cardTop,
                  borderRadius: BorderRadius.circular(_radius),
                  border: Border.all(color: _cardBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      value: _selectedSupplier,
                      decoration: InputDecoration(
                        labelText: '選擇供應商',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: _suppliers.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                      onChanged: (val) async {
                        if (val == null) return;
                        setState(() => _selectedSupplier = val);
                        await _loadSupplierInfo(val);
                        await _loadForecastData(val);
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildInput(_contactController, '聯絡人'),
                    _buildInput(_phoneController, '電話'),
                    _buildInput(_addressController, '地址'),
                    const SizedBox(height: 12),
                    _buildInput(_noteController, '備註（例如：請於下週一送貨）', maxLines: 2),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _purchaseData.isEmpty ? _buildEmptyCard(context) : _buildMaterialList(),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _selectedSupplier == null ? null : _exportPDF,
                  child: const Text('匯出 PDF', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 30),
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 24),
      decoration: BoxDecoration(
        color: _cardBottom,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Column(
        children: [
          Icon(Icons.info_outline, color: _accent, size: 42),
          SizedBox(height: 10),
          Text('目前無此供應商的預測資料',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87)),
          SizedBox(height: 8),
          Text(
            '請先至「銷貨預測」頁面選擇週次並確認數量，\n再回來匯出採購建議。',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey, height: 1.4),
          ),
        ],
      ),
    );
  }

  // 下方清單顯示：括號內用 unitSmall
  Widget _buildMaterialList() {
    return Column(
      children: _purchaseData.entries.map((entry) {
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: _cardTop,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.shopping_bag_outlined, color: _accent),
                  const SizedBox(width: 10),
                  FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('users')
                        .doc(_uid)
                        .collection('materials')
                        .where('name', isEqualTo: entry.key)
                        .limit(1)
                        .get()
                        .then((s) => s.docs.first),
                    builder: (context, snapshot) {
                      String display = entry.key;
                      if (snapshot.hasData) {
                        final data = snapshot.data!.data() as Map<String, dynamic>;
                        final unitSmall = data['unitSmall'] ?? '';
                        display = '${entry.key}（${entry.value} $unitSmall）';
                      }
                      return Text(display,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600));
                    },
                  ),
                ],
              ),
              SizedBox(
                width: 80,
                child: TextFormField(
                  textAlign: TextAlign.center,
                  initialValue: entry.value.toString(),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onChanged: (val) {
                    setState(() {
                      _purchaseData[entry.key] = double.tryParse(val) ?? entry.value;
                    });
                  },
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInput(TextEditingController c, String label, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.black87),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        ),
      ),
    );
  }
}
