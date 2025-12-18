import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ExpiredPage extends StatefulWidget {
  const ExpiredPage({super.key});

  @override
  State<ExpiredPage> createState() => _ExpiredPageState();
}

class _ExpiredPageState extends State<ExpiredPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _accent = Color(0xFF3B82F6);

  late DateTime _startDate;
  late DateTime _endDate;
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final lastMonday = now.subtract(Duration(days: now.weekday + 6));
    final lastSunday = lastMonday.add(const Duration(days: 6));
    _startDate = DateTime(lastMonday.year, lastMonday.month, lastMonday.day, 0, 0, 0);
    _endDate = DateTime(lastSunday.year, lastSunday.month, lastSunday.day, 23, 59, 59);
  }

  Future<void> _pickDateRange() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              height: 4,
              width: 40,
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(title: const Text('最近 7 天'), onTap: () => Navigator.pop(ctx, '7d')),
            const Divider(height: 1),
            ListTile(title: const Text('本週'), onTap: () => Navigator.pop(ctx, 'thisWeek')),
            const Divider(height: 1),
            ListTile(title: const Text('上週'), onTap: () => Navigator.pop(ctx, 'lastWeek')),
            const Divider(height: 1),
            ListTile(title: const Text('最近 30 天'), onTap: () => Navigator.pop(ctx, '30d')),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_calendar),
              title: const Text('自訂區間'),
              onTap: () => Navigator.pop(ctx, 'custom'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (picked == null) return;

    DateTime now = DateTime.now();
    DateTime s = _startDate, e = _endDate;

    if (picked == '7d') {
      e = DateTime(now.year, now.month, now.day, 23, 59, 59);
      s = e.subtract(const Duration(days: 6));
    } else if (picked == 'thisWeek') {
      final monday = now.subtract(Duration(days: now.weekday - 1));
      s = DateTime(monday.year, monday.month, monday.day);
      e = DateTime(now.year, now.month, now.day, 23, 59, 59);
    } else if (picked == 'lastWeek') {
      final monday = now.subtract(Duration(days: now.weekday + 6));
      final sunday = monday.add(const Duration(days: 6));
      s = DateTime(monday.year, monday.month, monday.day);
      e = DateTime(sunday.year, sunday.month, sunday.day, 23, 59, 59);
    } else if (picked == '30d') {
      e = DateTime(now.year, now.month, now.day, 23, 59, 59);
      s = e.subtract(const Duration(days: 29));
    } else if (picked == 'custom') {
      final result = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2022, 1, 1),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        helpText: '選擇日期區間',
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(primary: _accent),
            ),
            child: child!,
          );
        },
      );
      if (result != null) {
        s = DateTime(result.start.year, result.start.month, result.start.day, 0, 0, 0);
        e = DateTime(result.end.year, result.end.month, result.end.day, 23, 59, 59);
      } else {
        return;
      }
    }

    setState(() {
      _startDate = s;
      _endDate = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('原物料過期查詢'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Column(
        children: [
          _FilterBar(
            startDate: _startDate,
            endDate: _endDate,
            onPickRange: _pickDateRange,
            onKeywordChanged: (v) => setState(() => _keyword = v.trim()),
          ),
          Expanded(
            child: _ExpiredMaterialListView(
              uid: uid,
              start: _startDate,
              end: _endDate,
              keyword: _keyword,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.startDate,
    required this.endDate,
    required this.onPickRange,
    required this.onKeywordChanged,
  });

  final DateTime startDate;
  final DateTime endDate;
  final VoidCallback onPickRange;
  final ValueChanged<String> onKeywordChanged;

  static const Color _accent = Color(0xFF3B82F6);

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('yyyy/MM/dd');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xFFF4F6FB),
        border: Border(bottom: BorderSide(color: Color(0xFFE1E8F5))),
      ),
      child: Row(
        children: [
          Flexible(
            child: GestureDetector(
              onTap: onPickRange,
              child: Container(
                height: 40,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD7DFEE)),
                  color: Colors.white,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.event, size: 18, color: _accent),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${df.format(startDate)} ~ ${df.format(endDate)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: SizedBox(
              height: 40,
              child: TextField(
                onChanged: onKeywordChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 18, color: _accent),
                  hintText: '搜尋代碼 / 名稱 / 供應商',
                  hintStyle: const TextStyle(fontSize: 13),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFD7DFEE), width: 1),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpiredMaterialListView extends StatelessWidget {
  const _ExpiredMaterialListView({
    required this.uid,
    required this.start,
    required this.end,
    required this.keyword,
  });

  final String uid;
  final DateTime start;
  final DateTime end;
  final String keyword;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('yyyy-MM-dd');
    final startTs = Timestamp.fromDate(start);
    final endTs = Timestamp.fromDate(end);

    final stream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('expired_material_stock')
        .where('expiredAt', isGreaterThanOrEqualTo: startTs)
        .where('expiredAt', isLessThanOrEqualTo: endTs)
        .orderBy('expiredAt', descending: true)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snap.data!.docs;
        final kw = keyword.toLowerCase();
        final filtered = docs.where((d) {
          final data = d.data() as Map<String, dynamic>;
          final code = (data['materialCode'] ?? '').toString().toLowerCase();
          final name = (data['materialName'] ?? '').toString().toLowerCase();
          final supplier = (data['supplier'] ?? '').toString().toLowerCase();
          

          return kw.isEmpty || code.contains(kw) || name.contains(kw) || supplier.contains(kw);
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text('查無資料'));
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: filtered.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final data = filtered[i].data() as Map<String, dynamic>;
            final code = data['materialCode'] ?? '-';
            final name = data['materialName'] ?? '-';
            final qty = data['expiredQty'] ?? 0;
            final unit = data['unitSmall'] ?? '';
            final date = (data['expiredAt'] as Timestamp?)?.toDate();
            final rawReason = data['reason'] ?? data['note'] ?? '';
            final reason = rawReason == 'auto' ? '自動過期' : '手動過期';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE1E8F5)),
                boxShadow: const [
                  BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 3))
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.history, color: Color(0xFF3B82F6), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$code - $name',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F0FE),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '過期總量：$qty${unit.isNotEmpty ? ' $unit' : ''}',
                            style: const TextStyle(
                              color: Color.fromARGB(255, 59, 130, 246),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 13, color: Colors.black54),
                            const SizedBox(width: 4),
                            Text(
                              date != null ? df.format(date) : '-',
                              style: const TextStyle(fontSize: 12, color: Colors.black54),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '來源：$reason',
                          style: const TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
