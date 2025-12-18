import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum AlertFilter { all, outOfStock, belowSafe }

class SafetyAlertPage extends StatefulWidget {
  const SafetyAlertPage({super.key});

  @override
  State<SafetyAlertPage> createState() => _SafetyAlertPageState();
}

const Color _bgTop = Color(0xFFE8EEF6);
const Color _bgBottom = Color(0xFFF9FAFB);
const Color _cardBorder = Color(0xFFE1E8F5);
const Color _accent = Color(0xFF3B82F6);
const Color _chipSelected = Color(0xFFDCD5F5);
const Color _textMain = Color(0xFF222A41);

class _SafetyAlertPageState extends State<SafetyAlertPage> {
  final TextEditingController _keyword = TextEditingController();
  AlertFilter _filter = AlertFilter.all;

  bool _loading = false;
  String? _error;

  final Map<String, _Mat> _materials = {};
  final Map<String, double> _stockSum = {};

  DateTime get _todayStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw Exception('尚未登入');

      _materials.clear();
      final mats = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('materials')
          .get();

      for (final d in mats.docs) {
        final data = d.data();
        final code = (data['materialCode'] ?? data['code'] ?? d.id).toString();
        final name = (data['materialName'] ?? data['name'] ?? code).toString();
        final safe = _toDouble(data['safeStock']) ?? 0.0;
        final unitSmall = (data['unitSmall'] ?? '').toString();

        _materials[code] = _Mat(
          code: code,
          name: name,
          safeStock: safe,
          unitSmall: unitSmall,
        );
      }

      _stockSum.clear();
      final stocks = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('stock')
          .get();

      for (final d in stocks.docs) {
        final data = d.data();
        final code = (data['materialCode'] ?? data['code'])?.toString();
        if (code == null || code.isEmpty) continue;

        if (!_isNotExpired(data)) continue;

        final remaining =
            _toDouble(data['remainingTotal']) ??
            _toDouble(data['remaining']) ??
            _toDouble(data['totalRemaining']) ??
            0.0;

        if (remaining <= 0) continue;

        _stockSum[code] = (_stockSum[code] ?? 0) + remaining;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      setState(() => _loading = false);
    }
  }

  bool _isNotExpired(Map<String, dynamic> data) {
    final dynamic raw =
        data['expiryDate'] ?? data['expDate'] ?? data['date_exp'] ?? data['expiredAt'];
    if (raw == null) return true;

    DateTime? dt;
    if (raw is Timestamp) {
      dt = raw.toDate();
    } else if (raw is String) {
      for (final f in ['yyyy-MM-dd', 'yyyy/MM/dd', 'MM/dd/yyyy']) {
        try {
          dt = DateFormat(f).parseStrict(raw);
          break;
        } catch (_) {}
      }
    }
    if (dt == null) return true;
    return !dt.isBefore(_todayStart);
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = _buildAlertList();

    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('安全庫存警示查詢'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: '重新整理',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilters(),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('讀取發生錯誤：$_error', style: const TextStyle(color: Colors.red)),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: list.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 24),
                        Center(child: Text('目前沒有符合條件的警示')),
                        SizedBox(height: 24),
                      ],
                    )
                  : ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: _cardBorder),
                      itemBuilder: (_, i) => _buildTile(list[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          TextField(
            controller: _keyword,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: '輸入原物料編號或名稱',
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(40),
                borderSide: const BorderSide(color: _cardBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(40),
                borderSide: const BorderSide(color: _cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(40),
                borderSide: const BorderSide(color: _accent, width: 1.5),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildFilterChip('全部', AlertFilter.all),
              const SizedBox(width: 12),
              _buildFilterChip('庫存=0', AlertFilter.outOfStock),
              const SizedBox(width: 12),
              _buildFilterChip('低於安全庫存', AlertFilter.belowSafe),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, AlertFilter f) {
    final selected = _filter == f;
    return ChoiceChip(
      showCheckmark: false,
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            const Icon(Icons.check, size: 16, color: _textMain),
            const SizedBox(width: 6),
          ],
          Text(label),
        ],
      ),
      labelStyle: TextStyle(
        color: _textMain,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: _chipSelected,
      backgroundColor: Colors.white,
      side: const BorderSide(color: _cardBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (_) => setState(() => _filter = f),
    );
  }

  List<_Row> _buildAlertList() {
    final kw = _keyword.text.trim();
    final lower = kw.toLowerCase();
    final List<_Row> rows = [];
    for (final e in _materials.entries) {
      final mat = e.value;
      final stock = _stockSum[mat.code] ?? 0.0;
      final safe = mat.safeStock;

      late final _AlertType type;
      if (stock <= 0.0000001) {
        type = _AlertType.outOfStock;
      } else if (safe > 0 && stock < safe) {
        type = _AlertType.belowSafe;
      } else {
        type = _AlertType.normal;
      }

      if (kw.isNotEmpty) {
        final hit = mat.code.toLowerCase().contains(lower) ||
            mat.name.toLowerCase().contains(lower);
        if (!hit) continue;
      }

      if (_filter == AlertFilter.outOfStock && type != _AlertType.outOfStock) continue;
      if (_filter == AlertFilter.belowSafe && type != _AlertType.belowSafe) continue;

      rows.add(_Row(mat: mat, stock: stock, type: type));
    }

    rows.sort((a, b) {
      final pa = _codePrefix(a.mat.code).compareTo(_codePrefix(b.mat.code));
      if (pa != 0) return pa;
      return _codeNumber(a.mat.code).compareTo(_codeNumber(b.mat.code));
    });

    return rows;
  }

  String _codePrefix(String code) {
    final m = RegExp(r'^([A-Za-z]+)').firstMatch(code);
    return m != null ? m.group(1)! : '';
  }

  int _codeNumber(String code) {
    final m = RegExp(r'(\d+)').firstMatch(code);
    return m != null ? int.tryParse(m.group(1)!) ?? 0 : 0;
  }

  Widget _buildTile(_Row r) {
    final mat = r.mat;
    final stock = r.stock;
    final safe = mat.safeStock;
    final unit = mat.unitSmall.isNotEmpty ? mat.unitSmall : '';

    Color dot;
    IconData icon;
    String label;
    if (r.type == _AlertType.outOfStock) {
      dot = Colors.red;
      icon = Icons.error_outline;
      label = '庫存不足';
    } else if (r.type == _AlertType.belowSafe) {
      dot = Colors.orange;
      icon = Icons.warning_amber_rounded;
      label = '低於安全庫存';
    } else {
      dot = Colors.green;
      icon = Icons.check_circle_outline;
      label = '正常';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ListTile(
        leading: Icon(icon, color: dot),
        title: Text(
          '${mat.code} - ${mat.name}',
          style: const TextStyle(fontWeight: FontWeight.w700, color: _textMain),
        ),
        subtitle: Text(
          '剩餘：${_fmt(stock)}${unit.isNotEmpty ? ' $unit' : ''}    '
          '安全庫存：${_fmt(safe)}${unit.isNotEmpty ? '        ' : ''}    '
          '狀態：$label',
          style: const TextStyle(height: 1.3),
        ),
        trailing: _buildBadge(r),
        onTap: () {},
      ),
    );
  }

  Widget _buildBadge(_Row r) {
    switch (r.type) {
      case _AlertType.outOfStock:
        return _pill('缺貨', Colors.red);
      case _AlertType.belowSafe:
        final double gap =
            (r.mat.safeStock - r.stock).clamp(0.0, double.infinity).toDouble();
        return _pill('建議補 ${_fmt(gap)}', Colors.orange);
      case _AlertType.normal:
        if (_filter == AlertFilter.all) {
          return _pill('正常', Colors.green);
        }
        return const SizedBox.shrink();
    }
  }

  Widget _pill(String text, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        border: Border.all(color: c.withOpacity(0.4)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(color: c, fontWeight: FontWeight.w700),
      ),
    );
  }

  String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(2);
  }
}

class _Mat {
  final String code;
  final String name;
  final double safeStock;
  final String unitSmall;
  _Mat({
    required this.code,
    required this.name,
    required this.safeStock,
    required this.unitSmall,
  });
}

enum _AlertType { outOfStock, belowSafe, normal }

class _Row {
  final _Mat mat;
  final double stock;
  final _AlertType type;
  _Row({required this.mat, required this.stock, required this.type});
}
