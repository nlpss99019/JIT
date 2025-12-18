import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

class HistorySalesPage extends StatefulWidget {
  const HistorySalesPage({super.key});

  @override
  State<HistorySalesPage> createState() => _HistorySalesPageState();
}

class _HistorySalesPageState extends State<HistorySalesPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _accent = Color(0xFF3B82F6);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _appBarColor = Color(0xFFF3F4F6);
  static const double _cardRadius = 20;

  final uid = FirebaseAuth.instance.currentUser!.uid;

  String? _selectedProductId;
  int _selectedWeekOffset = 0;
  List<Map<String, dynamic>> _productList = [];

  Map<int, int> dailySalesQty = {};
  Map<int, double> dailySalesRevenue = {};
  double totalRevenue = 0;
  int totalQty = 0;

  final weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];
  bool showRevenue = false;

  @override
  void initState() {
    super.initState();
    _fetchProductList();
  }

  Future<void> _fetchProductList() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .get();
    final products = snapshot.docs.map((e) {
      final data = e.data();
      return {'id': e.id, 'name': data['name'] ?? '未命名商品'};
    }).toList();
    setState(() {
      _productList = products;
    });
    if (products.isNotEmpty) {
      _selectedProductId = products.first['id'];
      await fetchSalesData();
    }
  }

  Future<void> fetchSalesData() async {
    if (_selectedProductId == null) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekday = now.weekday;
    final thisMonday = today.subtract(Duration(days: weekday - 1));
    final weekStart =
        thisMonday.subtract(Duration(days: 7 * _selectedWeekOffset));
    final weekEnd = weekStart.add(const Duration(days: 7));

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('sales')
        .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(weekStart))
        .where('timestamp', isLessThan: Timestamp.fromDate(weekEnd))
        .where('productId', isEqualTo: _selectedProductId)
        .get();

    Map<int, int> tempDailyQty = {};
    Map<int, double> tempDailyRevenue = {};
    double tempTotalRevenue = 0;
    int tempTotalQty = 0;

    double? cachedPrice;
    Future<double> getProductPrice() async {
      if (cachedPrice != null) return cachedPrice!;
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('products')
          .doc(_selectedProductId)
          .get();
      cachedPrice = (doc.data()?['price'] is num)
          ? (doc.data()?['price'] as num).toDouble()
          : 0.0;
      return cachedPrice!;
    }

    for (var doc in snapshot.docs) {
      final data = doc.data();
      DateTime ts = (data['timestamp'] as Timestamp).toDate();
      int weekday = ts.weekday;
      int qty = data['quantity'] ?? 0;

      double price;
      if (data['price'] != null && (data['price'] is num)) {
        price = (data['price'] as num).toDouble();
      } else {
        price = await getProductPrice();
      }

      tempDailyQty[weekday] = (tempDailyQty[weekday] ?? 0) + qty;
      tempDailyRevenue[weekday] =
          (tempDailyRevenue[weekday] ?? 0) + (qty * price);
      tempTotalQty += qty;
      tempTotalRevenue += qty * price;
    }

    setState(() {
      dailySalesQty = tempDailyQty;
      dailySalesRevenue = tempDailyRevenue;
      totalQty = tempTotalQty;
      totalRevenue = tempTotalRevenue;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('歷史銷貨紀錄'),
        backgroundColor: _appBarColor,
        elevation: 0,
        foregroundColor: Colors.black87,
        actions: [
          IconButton(
            icon: Icon(
              showRevenue ? Icons.attach_money : Icons.shopping_cart,
              color: _accent,
            ),
            tooltip: showRevenue ? '切換至數量圖' : '切換至金額圖',
            onPressed: () => setState(() => showRevenue = !showRevenue),
          )
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_bgTop, _bgBottom],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: RefreshIndicator(
          onRefresh: fetchSalesData,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _chartCard(
                title: '選擇商品',
                child: DropdownButtonFormField<String>(
                  value: _selectedProductId,
                  isExpanded: true,
                  decoration: _inputDeco(),
                  items: _productList.map((p) {
                    return DropdownMenuItem<String>(
                      value: p['id'],
                      child: Text('${p['id']} - ${p['name']}'),
                    );
                  }).toList(),
                  onChanged: (val) async {
                    setState(() => _selectedProductId = val);
                    await fetchSalesData();
                  },
                ),
              ),
              const SizedBox(height: 12),

              _chartCard(
                title: '選擇週數',
                child: DropdownButtonFormField<int>(
                  value: _selectedWeekOffset,
                  isExpanded: true,
                  decoration: _inputDeco(),
                  items: List.generate(5, (i) {
                    final label = i == 0 ? '本週' : '前${i}週';
                    return DropdownMenuItem<int>(
                      value: i,
                      child: Text(label),
                    );
                  }),
                  onChanged: (val) async {
                    setState(() => _selectedWeekOffset = val ?? 0);
                    await fetchSalesData();
                  },
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _infoCard(
                      '總銷量（份）',
                      '$totalQty',
                      Icons.shopping_cart_outlined,
                      Colors.blueAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _infoCard(
                      '總金額（元）',
                      NumberFormat("#,##0").format(totalRevenue),
                      Icons.monetization_on_outlined,
                      Colors.green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _chartCard(
                title: showRevenue ? '銷售金額趨勢（單週）' : '銷售量趨勢（單週）',
                child: SizedBox(
                  height: 240,
                  child: LineChart(
                    LineChartData(
                      gridData: FlGridData(show: true, drawVerticalLine: false),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (value, meta) => Text(
                              showRevenue
                                  ? NumberFormat.compact().format(value.toInt())
                                  : value.toInt().toString(),
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                        rightTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false), // ❌ 隱藏右側數字
                        ),
                        topTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false), // ❌ 隱藏上方數字
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 30,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              const days = ['一', '二', '三', '四', '五', '六', '日'];
                              int index = value.toInt();
                              if (index >= 0 && index < days.length) {
                                return Text(days[index],
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.black87));
                              }
                              return const SizedBox();
                            },
                          ),
                        ),
                      ),
                      borderData: FlBorderData(
                        show: true,
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(7, (i) {
                            final day = i + 1;
                            final value = showRevenue
                                ? (dailySalesRevenue[day] ?? 0)
                                : (dailySalesQty[day] ?? 0).toDouble();
                            return FlSpot(i.toDouble(), value);
                          }),
                          isCurved: false,
                          color: showRevenue ? Colors.green : _accent,
                          barWidth: 3,
                          isStrokeCapRound: true,
                          dotData: FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              colors: [
                                (showRevenue ? Colors.green : _accent)
                                    .withOpacity(0.3),
                                (showRevenue ? Colors.green : _accent)
                                    .withOpacity(0.05),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ],
                      minY: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              _chartCard(
                title: '每日銷售摘要',
                child: Table(
                  border: TableBorder.symmetric(
                    inside: BorderSide(color: Colors.grey.shade300),
                  ),
                  columnWidths: const {
                    0: FlexColumnWidth(1.2),
                    1: FlexColumnWidth(1),
                    2: FlexColumnWidth(1),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(color: _accent.withOpacity(0.08)),
                      children: const [
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Center(
                              child: Text('星期',
                                  style: TextStyle(fontWeight: FontWeight.bold))),
                        ),
                        Center(
                            child: Text('銷量（份）',
                                style: TextStyle(fontWeight: FontWeight.bold))),
                        Center(
                            child: Text('金額（元）',
                                style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                    ),
                    for (int i = 1; i <= 7; i++)
                      TableRow(children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Center(child: Text(weekdayLabels[i - 1])),
                        ),
                        Center(
                            child: Text('${dailySalesQty[i] ?? 0}',
                                style:
                                    const TextStyle(fontWeight: FontWeight.w500))),
                        Center(
                            child: Text(
                                NumberFormat("#,##0")
                                    .format(dailySalesRevenue[i] ?? 0),
                                style:
                                    const TextStyle(fontWeight: FontWeight.w500))),
                      ]),
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco() => InputDecoration(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _cardBorder),
        ),
        filled: true,
        fillColor: Colors.white,
      );

  Widget _infoCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_cardRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontSize: 14, color: Colors.black54)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _chartCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_cardTop, _cardBottom],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(_cardRadius),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}