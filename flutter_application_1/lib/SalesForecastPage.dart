import 'dart:ui' show FontFeature;
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pie_chart/pie_chart.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:csv/csv.dart';
import 'package:universal_html/html.dart' as html; // web 下載
import 'dart:convert' show utf8; // 為了正確輸出 UTF-8 + BOM


class SalesForecastPage extends StatefulWidget {
  const SalesForecastPage({super.key});

  @override
  State<SalesForecastPage> createState() => _SalesForecastPageState();
}

class _SalesForecastPageState extends State<SalesForecastPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _accent = Color(0xFF3B82F6);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const double _cardRadius = 20;
  static const Color _appBarColor = Color(0xFFF3F4F6);

  int _weeksLookback = 6;
  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};

  Map<String, int> _forecastByProduct = {};
  Map<int, Map<String, int>> _dailyForecastByProduct = {
    for (var d = 1; d <= 7; d++) d: <String, int>{}
  };
  final Map<String, String> _productName = {};

  final Map<String, String> _materialName = {};
  final Map<String, String> _materialSupplier = {};
  final Map<String, String> _materialSmallUnit = {};
  final Map<String, List<BomItem>> _bomCache = {};

  Map<int, Map<String, double>> _nextWeekNeedsByWeekday = {
    for (var d = 1; d <= 7; d++) d: <String, double>{}
  };

  bool _hideZero = true;
  bool _loading = false;
  String? _error;
  String? _selectedMaterial;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _runForecast();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // -------------------- 匯出工具 --------------------
  Future<void> _saveAndShareCsv(String filename, String csv) async {
    try {
      // 加上 UTF-8 BOM，讓 Windows Excel 正確辨識中文
      final String bomCsv = '\uFEFF$csv';
      final List<int> bytes = utf8.encode(bomCsv);

      if (kIsWeb) {
        // Web 直接下載
        final blob = html.Blob([bytes], 'text/csv;charset=utf-8');
        final url = html.Url.createObjectUrlFromBlob(blob);
        final a = html.AnchorElement(href: url)..setAttribute('download', filename);
        a.click();
        html.Url.revokeObjectUrl(url);
        return;
      }

      // iOS / Android / Desktop：存到暫存夾，再用分享視窗
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes, flush: true); // 用 bytes（含 BOM）
      await Share.shareXFiles([XFile(file.path)], text: filename);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('匯出失敗：$e')),
      );
    }
  }

  Future<void> _exportSalesForecastCsv() async {
    final headers = <String>[
      'ProductId', 'ProductName', '週一', '週二', '週三', '週四', '週五', '週六', '週日', 'Total'
    ];
    final rows = <List<dynamic>>[headers];

    for (final e in _forecastByProduct.entries) {
      final pid = e.key;
      final name = _productName[pid] ?? pid;
      final dayQty = List<int>.generate(7, (i) {
        final wd = i + 1;
        final m = _dailyForecastByProduct[wd] ?? const {};
        return (m[pid] ?? 0);
      });
      rows.add([pid, name, ...dayQty, e.value]);
    }

    final csv = const ListToCsvConverter(eol: '\r\n').convert(rows);
    await _saveAndShareCsv('sales_forecast.csv', csv);
  }

  Future<void> _exportSuppliersCsv() async {
    final headers = ['Weekday','Supplier','MaterialCode','MaterialName','Qty','Unit'];
    final rows = <List<dynamic>>[headers];

    final days = _selectedWeekdays.toList()..sort();
    for (final wd in days) {
      final map = Map<String, double>.from(_nextWeekNeedsByWeekday[wd] ?? {});
      if (_hideZero) map.removeWhere((_, v) => v <= 0);
      if (_selectedMaterial != null) {
        map.removeWhere((code, _) => code != _selectedMaterial);
      }

      final bySupplier = <String, List<MapEntry<String,double>>>{};
      map.forEach((code, qty) {
        final sp = _materialSupplier[code] ?? '—';
        (bySupplier[sp] ??= []).add(MapEntry(code, qty));
      });

      for (final sp in (bySupplier.keys.toList()..sort())) {
        for (final e in bySupplier[sp]!..sort((a,b)=>b.value.compareTo(a.value))) {
          final code = e.key;
          final qty  = e.value;
          final name = _materialName[code] ?? code;
          final unit = _materialSmallUnit[code] ?? '';
          rows.add([_weekdayShort(wd), sp, code, name, _fmtNum(qty), unit]);
        }
      }
    }

    final csv = const ListToCsvConverter(eol: '\r\n').convert(rows);
    await _saveAndShareCsv('suppliers_daily_usage.csv', csv);
  }

  // -------------------- 資料載入與計算 --------------------
  Future<void> _runForecast() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw Exception('尚未登入');

      await _loadAllProductNames(uid);
      await _loadMaterialMaster(uid);

      final res = await _forecastByWeekdayPatternCustom(
        uid,
        weeks: _weeksLookback,
        weekdaysSelected: _selectedWeekdays,
      );
      _forecastByProduct = Map.fromEntries(
        res.totalByProduct.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)),
      );
      _dailyForecastByProduct = res.dailyByProduct;

      _nextWeekNeedsByWeekday =
          await _expandNeedsByWeekdayToSmallUnit(uid, _dailyForecastByProduct);
      await _saveForecastResultsToFirestore(uid);
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // 🔵 儲存預測結果到 Firestore
  Future<void> _saveForecastResultsToFirestore(String uid) async {
    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('forecast_recommendations');

    // 先清空舊資料（防止重複）
    final oldDocs = await ref.get();
    for (final doc in oldDocs.docs) {
      await doc.reference.delete();
    }

    // 合併所有星期的原物料需求量
    final Map<String, double> totalNeeds = {};
    for (final dayMap in _nextWeekNeedsByWeekday.values) {
      dayMap.forEach((code, qty) {
        totalNeeds[code] = (totalNeeds[code] ?? 0) + qty;
      });
    }

    // 寫入 Firestore
    final batch = FirebaseFirestore.instance.batch();
    for (final entry in totalNeeds.entries) {
      final code = entry.key;
      final docRef = ref.doc(code);
      batch.set(docRef, {
        'materialCode': code,
        'materialName': _materialName[code] ?? '',
        'recommendQty': entry.value,
        'smallUnit': _materialSmallUnit[code] ?? '',
        'supplier': _materialSupplier[code] ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ 預測結果已儲存到 Firestore')),
      );
    }
  }

  Future<void> _loadAllProductNames(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .get();
    for (final d in snap.docs) {
      final data = d.data();
      final pid = d.id;
      final name = (data['name'] ?? data['productName'] ?? pid).toString();
      _productName[pid] = name;
    }
  }

  Future<void> _loadMaterialMaster(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials')
        .get();
    for (final d in snap.docs) {
      final m = d.data();
      final code = (m['code'] ?? m['materialCode'] ?? '').toString();
      if (code.isEmpty) continue;

      final name = (m['name'] ?? m['materialName'] ?? '').toString();
      if (name.isNotEmpty) _materialName[code] = name;

      final supplier = (m['factory'] ?? m['supplier'] ?? '').toString().trim();
      if (supplier.isNotEmpty) _materialSupplier[code] = supplier;

      // ✅ 小單位：優先讀 unitSmall，其次 smallUnit / minorUnit
      final su = (m['unitSmall'] ?? m['smallUnit'] ?? m['minorUnit'] ?? '')
          .toString()
          .trim();
      if (su.isNotEmpty) _materialSmallUnit[code] = su;
    }
  }

  Future<List<Map<String, dynamic>>> _loadSalesBetween(
      DateTime start, DateTime endExclusive) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('sales')
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThan: Timestamp.fromDate(endExclusive))
          .get();

      return snap.docs.map((d) {
        final m = d.data();
        final pid = (m['productId'] ?? '').toString();
        final pn = m['productName'];
        if (pid.isNotEmpty && pn is String && pn.isNotEmpty) {
          _productName[pid] = pn;
        }
        DateTime? t;
        final v = m['timestamp'];
        if (v is Timestamp) t = v.toDate();
        return {...m, '_time': t};
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<BomItem>> _getBom(String uid, String productId) async {
    if (_bomCache.containsKey(productId)) return _bomCache[productId]!;
    final base = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(productId);

    final subSnap = await base.collection('bom').get();
    List<BomItem> list = [];
    if (subSnap.docs.isNotEmpty) {
      list = subSnap.docs.map((d) {
        final m = d.data();
        final code =
            (m['materialCode'] ?? m['code'] ?? m['materialId'] ?? '').toString();
        final nm = (m['materialName'] ?? m['name']);
        final qty = (m['usagePerProduct'] ?? m['quantity'] ?? 0);
        return BomItem(
          materialCode: code,
          materialName: nm is String ? nm : nm?.toString(),
          usagePerProduct:
              (qty is num) ? qty.toDouble() : double.tryParse('$qty') ?? 0.0,
        );
      }).toList();
    } else {
      final doc = await base.get();
      if (doc.exists) {
        final data = doc.data();
        final arr = data?['materials'];
        if (arr is List) {
          list = arr.map((e) {
            final Map m = e as Map;
            final code =
                (m['materialCode'] ?? m['code'] ?? m['materialId'] ?? '')
                    .toString();
            final nm = (m['materialName'] ?? m['name']);
            final qty =
                (m['usagePerProduct'] ?? m['perQty'] ?? m['quantity'] ?? 0);
            return BomItem(
              materialCode: code,
              materialName: nm is String ? nm : nm?.toString(),
              usagePerProduct:
                  (qty is num) ? qty.toDouble() : double.tryParse('$qty') ?? 0.0,
            );
          }).cast<BomItem>().toList();
        }
      }
    }
    _bomCache[productId] = list;
    return list;
  }

  Future<Map<int, Map<String, double>>> _expandNeedsByWeekdayToSmallUnit(
    String uid,
    Map<int, Map<String, int>> dailyProducts,
  ) async {
    final result = <int, Map<String, double>>{
      for (var d = 1; d <= 7; d++) d: <String, double>{}
    };

    for (final entry in dailyProducts.entries) {
      final wd = entry.key;
      if (!_selectedWeekdays.contains(wd)) continue;

      final perProduct = entry.value;
      final byMaterial = result[wd]!;

      for (final e in perProduct.entries) {
        final pid = e.key;
        final qty = e.value;
        if (qty <= 0) continue;

        final bom = await _getBom(uid, pid);
        for (final b in bom) {
          if (b.usagePerProduct <= 0) continue;
          byMaterial[b.materialCode] =
              (byMaterial[b.materialCode] ?? 0) + b.usagePerProduct * qty;

          final nm = (b.materialName ?? '').trim();
          if (nm.isNotEmpty) _materialName[b.materialCode] = nm;
        }
      }
    }
    return result;
  }

  Future<_WeekdayForecast> _forecastByWeekdayPatternCustom(
    String uid, {
    required int weeks,
    required Set<int> weekdaysSelected,
  }) async {
    if (weeks <= 0) weeks = 1;

    final now = DateTime.now();
    final today0 = DateTime(now.year, now.month, now.day);
    final thisMon0 =
        today0.subtract(Duration(days: today0.weekday - DateTime.monday));
    final start = thisMon0.subtract(Duration(days: weeks * 7));
    final end = thisMon0;

    final sales = await _loadSalesBetween(start, end);

    final Map<String, List<int>> series = {};
    for (final m in sales) {
      final pid = (m['productId'] ?? '').toString();
      final t = m['_time'] as DateTime?;
      final q = m['quantity'];
      final qty = (q is num) ? q.toInt() : int.tryParse('$q') ?? 0;
      if (pid.isEmpty || t == null) continue;

      final wd = t.weekday;
      final key = '$pid#$wd';
      (series[key] ??= []).add(qty);
    }

    final Map<String, int> avgByPidWeekday = {};
    series.forEach((k, v) {
      if (v.isEmpty) return;
      final avg = (v.reduce((a, b) => a + b) / v.length).round();
      avgByPidWeekday[k] = avg;
    });

    final Map<int, Map<String, int>> daily = {
      for (int wd = 1; wd <= 7; wd++) wd: <String, int>{}
    };
    final Map<String, int> total = {};

    for (int wd = 1; wd <= 7; wd++) {
      if (!weekdaysSelected.contains(wd)) continue;
      final map = daily[wd]!;
      avgByPidWeekday.forEach((key, value) {
        if (!key.endsWith('#$wd')) return;
        final pid = key.split('#').first;
        if (value <= 0) return;
        map[pid] = value;
        total[pid] = (total[pid] ?? 0) + value;
      });
    }

    return _WeekdayForecast(totalByProduct: total, dailyByProduct: daily);
  }

  // -------------------- UI --------------------
  List<DropdownMenuItem<String>> get _materialDropdownItems {
    final codes = _materialName.keys.toList()..sort();
    return codes
        .map((code) => DropdownMenuItem(
              value: code,
              child: Text('${_materialName[code] ?? code}（$code）'),
            ))
        .toList();
  }

  List<DropdownMenuItem<String?>> get _materialDropdownItemsWithAll {
    final items = <DropdownMenuItem<String?>>[];

    items.add(const DropdownMenuItem<String?>(
      value: null,
      child: Text('全部（顯示所有原物料）'),
    ));

    final codes = _materialName.keys.toList()..sort();
    items.addAll(codes.map((code) {
      final name = _materialName[code] ?? code;
      return DropdownMenuItem<String?>(
        value: code,
        child: Text('$name（$code）'),
      );
    }));

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
            ? Center(child: Text('發生錯誤：\n$_error'))
            : TabBarView(
                controller: _tabController,
                children: [
                  RefreshIndicator(
                    onRefresh: _runForecast,
                    child: _buildProductForecastTab(),
                  ),
                  RefreshIndicator(
                    onRefresh: _runForecast,
                    child: _buildNextWeekMaterialTab(),
                  ),
                ],
              );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: _appBarColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.black87,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        title: const Text('銷貨預測（週 / 原料日耗用）'),
        actions: [
          IconButton(
            tooltip: '匯出 CSV',
            icon: const Icon(Icons.download),
            onPressed: () {
              if (_tabController.index == 0) {
                _exportSalesForecastCsv();
              } else {
                _exportSuppliersCsv();
              }
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.black87,
          indicatorColor: _accent,
          tabs: const [
            Tab(text: '📈 銷售預測'),
            Tab(text: '🏪 依供應商（日耗用）'),
          ],
        ),
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: body,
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

  // Tab 1：銷售預測（商品 → 各星期占比餅圖：百分比＋白底）
  Widget _buildProductForecastTab() {
    final entries = _forecastByProduct.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _card(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📏 設定',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('回看週數：'),
                    const SizedBox(width: 6),
                    DropdownButton<int>(
                      value: _weeksLookback,
                      isDense: true,
                      items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                            value: i + 1, child: Text('${i + 1} 週')),
                      ),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _weeksLookback = v);
                        _runForecast();
                      },
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        setState(
                            () => _selectedWeekdays.addAll([1, 2, 3, 4, 5, 6, 7]));
                        _runForecast();
                      },
                      child: const Text('全選'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => _selectedWeekdays.clear());
                        _runForecast();
                      },
                      child: const Text('清空'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('納入的星期：'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(7, (i) {
                    final wd = i + 1;
                    final selected = _selectedWeekdays.contains(wd);
                    return FilterChip(
                      selected: selected,
                      label: Text(_weekdayShort(wd)),
                      onSelected: (val) {
                        setState(() {
                          if (val) {
                            _selectedWeekdays.add(wd);
                          } else {
                            _selectedWeekdays.remove(wd);
                          }
                        });
                        _runForecast();
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('下週預測（合計｜圓餅圖顯示每日比例）',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ...entries.map((e) {
          final pid = e.key;
          final name = _productName[pid] ?? pid;
          final total = e.value;

          final Map<String, double> dataMap = {};
          final days = _selectedWeekdays.toList()..sort();
          for (final wd in days) {
            final m = _dailyForecastByProduct[wd] ?? const {};
            final qty = m[pid] ?? 0;
            if (qty > 0) dataMap[_weekdayShort(wd)] = qty.toDouble();
          }

          return _card(
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  if (dataMap.isEmpty)
                    const Text('無預測資料', style: TextStyle(color: Colors.grey))
                  else
                    PieChart(
                      dataMap: dataMap,
                      chartType: ChartType.disc,
                      chartRadius: 130,
                      chartValuesOptions: const ChartValuesOptions(
                        showChartValues: false,
                        showChartValuesInPercentage: true,
                        showChartValuesOutside: false,
                        decimalPlaces: 0,
                        showChartValueBackground: true,
                        chartValueBackgroundColor: Colors.white,
                      ),
                      legendOptions: const LegendOptions(
                        showLegends: true,
                        legendPosition: LegendPosition.right,
                      ),
                      colorList: const [
                        Colors.blue,
                        Colors.green,
                        Colors.orange,
                        Colors.purple,
                        Colors.red,
                        Colors.brown,
                        Colors.teal,
                      ],
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text('總預測量：$total',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // Tab 2：依供應商（日耗用）→ 供應商卡片內圓餅圖（切片顯示百分比、下方清單顯示數量）
  Widget _buildNextWeekMaterialTab() {
    final days = _selectedWeekdays.toList()..sort();
    if (days.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          Text('尚未勾選任何星期，請在「📈 銷售預測」分頁選擇星期後再查看。'),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _card(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: const [
                Icon(Icons.info_outline, color: _accent, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '以下數字皆為小單位（例如：顆、包、片…）',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        _card(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.tune, color: _accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<String?>(
                        value: _selectedMaterial,
                        hint: const Text('請選擇原物料（只顯示該原物料）'),
                        isExpanded: true,
                        items: _materialDropdownItemsWithAll,
                        onChanged: (val) {
                          setState(() => _selectedMaterial = val);
                        },
                      ),
                    ),
                  ],
                ),
                if (_selectedMaterial != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '顯示單位：${(_materialSmallUnit[_selectedMaterial!] ?? '小單位')}${_materialSupplier[_selectedMaterial!] != null ? '｜供應商：${_materialSupplier[_selectedMaterial!]}' : ''}',
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                  ),
                const SizedBox(height: 8),
                FilterChip(
                  selected: _hideZero,
                  label: const Text('隱藏 0 用量'),
                  onSelected: (s) => setState(() => _hideZero = s),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        _card(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Text(
              '每個星期以「各供應商 → 其底下品項占比」的圓餅圖呈現；若已選擇特定原物料，則僅統計該原物料。',
              style: TextStyle(color: Colors.grey[800]),
            ),
          ),
        ),
        const SizedBox(height: 12),

        ...days.map((wd) {
          final raw =
              Map<String, double>.from(_nextWeekNeedsByWeekday[wd] ?? {});
          if (_hideZero) raw.removeWhere((_, v) => v <= 0);
          if (_selectedMaterial != null) {
            raw.removeWhere((code, _) => code != _selectedMaterial);
          }

          final title = _weekdayShort(wd);

          return _ExpandableDayCard(
            title: title,
            summary: '項目 ${raw.length}',
            borderColor: _cardBorder,
            radius: _cardRadius,
            child: _listBySupplierWithPie(raw),
          );
        }),
      ],
    );
  }

  /// 依供應商分組，供應商卡片內以圓餅圖呈現該供應商底下各品項占比
  /// - 圓餅圖切片顯示「百分比 + 白底」
  /// - 圖下方列出「品項 + 數量（含小單位）」清單
  Widget _listBySupplierWithPie(Map<String, double> needs) {
    final Map<String, List<MapEntry<String, double>>> groups = {};
    needs.forEach((code, qty) {
      final sp = _materialSupplier[code] ?? '—';
      (groups[sp] ??= []).add(MapEntry(code, qty));
    });

    final suppliers = groups.keys.toList()..sort();
    return Column(
      children: suppliers.map((sp) {
        final list = groups[sp]!..sort((a, b) => b.value.compareTo(a.value));

        final Map<String, double> dataMap = {};
        for (final e in list) {
          final code = e.key;
          final qty = e.value;
          if (qty <= 0) continue;
          final name = _materialName[code] ?? code;
          dataMap['$name（$code）'] = (dataMap['$name（$code）'] ?? 0) + qty;
        }

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _cardBorder),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.store, size: 18, color: _accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(sp,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (dataMap.isEmpty)
                const Text('無資料', style: TextStyle(color: Colors.grey))
              else ...[
                PieChart(
                  dataMap: dataMap,
                  chartType: ChartType.disc,
                  chartRadius: 150,
                  chartValuesOptions: const ChartValuesOptions(
                    showChartValues: false,
                    showChartValuesInPercentage: true, // 百分比
                    decimalPlaces: 0,
                    showChartValueBackground: true,   // 白色底
                    chartValueBackgroundColor: Colors.white,
                  ),
                  legendOptions: const LegendOptions(
                    showLegends: true,
                    legendPosition: LegendPosition.right,
                  ),
                  colorList: const [
                    Colors.blue,
                    Colors.green,
                    Colors.orange,
                    Colors.purple,
                    Colors.red,
                    Colors.brown,
                    Colors.teal,
                    Colors.indigo,
                    Colors.cyan,
                  ],
                ),
                const SizedBox(height: 10),

                // 圖下列出：品項 + 數量（含小單位）
                Column(
                  children: list.map((e) {
                    final code = e.key;
                    final qty = e.value;
                    if (qty <= 0) return const SizedBox.shrink();
                    final name = _materialName[code] ?? code;
                    final unit = _materialSmallUnit[code];
                    final label = unit == null || unit.isEmpty
                        ? '$name（$code）'
                        : '$name（$code）· 單位：$unit';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text('• $name   ($code)')),
                          // ✅ 數量顯示加「小單位」，項目數不影響
                          _qtyPill(unit == null || unit.isEmpty
                              ? _fmtNum(qty)
                              : '${_fmtNum(qty)} $unit'),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _qtyPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _accent.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFeatures: [FontFeature.tabularFigures()],
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _weekdayShort(int wd) {
    const arr = ['一', '二', '三', '四', '五', '六', '日'];
    if (wd < 1 || wd > 7) return '$wd';
    return '週${arr[wd - 1]}';
  }

  String _fmtNum(num v) =>
      v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);
}

// -------------------- 型別 --------------------
class BomItem {
  final String materialCode;
  final String? materialName;
  final double usagePerProduct;
  BomItem({
    required this.materialCode,
    required this.usagePerProduct,
    this.materialName,
  });
}

class _WeekdayForecast {
  final Map<String, int> totalByProduct;
  final Map<int, Map<String, int>> dailyByProduct;
  _WeekdayForecast({
    required this.totalByProduct,
    required this.dailyByProduct,
  });
}

// -------------------- 可摺疊卡片 --------------------
class _ExpandableDayCard extends StatefulWidget {
  final String title;
  final String summary;
  final Widget child;
  final Color borderColor;
  final double radius;

  const _ExpandableDayCard({
    required this.title,
    required this.summary,
    required this.child,
    this.borderColor = const Color(0xFFE1E8F5),
    this.radius = 20,
  });

  @override
  State<_ExpandableDayCard> createState() => _ExpandableDayCardState();
}

class _ExpandableDayCardState extends State<_ExpandableDayCard> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: widget.borderColor),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(widget.radius),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Text(widget.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(widget.summary,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                  const Spacer(),
                  Icon(_open
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}
