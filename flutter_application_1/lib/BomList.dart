import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'editProductBOM.dart';

class BOMListPage extends StatelessWidget {
  const BOMListPage({super.key});
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(
        body: Center(child: Text('尚未登入')),
      );
    }

    final productsRef = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title: const Text('商品 BOM 表', style: TextStyle(fontWeight: FontWeight.w600)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE6EBF4)),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: StreamBuilder<QuerySnapshot>(
          stream: productsRef.orderBy('code').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const Center(
                child: Text('尚無商品資料', style: TextStyle(color: Colors.black54)),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index].data() as Map<String, dynamic>;
                final docId = docs[index].id;

                final code = (data['code'] ?? '').toString();
                final name = (data['name'] ?? '').toString();

                final materialsRaw = (data['materials'] as List?) ?? const [];
                final materials = materialsRaw.map<Map<String, dynamic>>((m) {
                  final matName = (m['name'] ?? '').toString();
                  final qty = (m['quantity'] is num)
                      ? (m['quantity'] as num).toDouble()
                      : double.tryParse('${m['quantity'] ?? 0}') ?? 0.0;

                  final unitBig = (m['unitBig'] ?? m['unit'] ?? '').toString();
                  final unitSmall = (m['unitSmall'] ?? '').toString();
                  final unitCount = (m['unitCount'] ?? m['unitcount'] ?? 1);

                  String unitDisplay = '';
                  if (unitSmall.isNotEmpty) {
                    unitDisplay = unitSmall;
                  } else if (unitBig.isNotEmpty) {
                    unitDisplay = unitBig;
                  }

                  return {
                    'name': matName,
                    'quantity': qty,
                    'unitDisplay': unitDisplay,
                    'unitCount': unitCount,
                  };
                }).toList();

                // ✅ 修正：Badge 改用完整商品編號（不再 substring 掉第一個字）
                final codeTail = code;

                return _BOMCard(
                  codeTail: codeTail,
                  title: '$code - $name',
                  materials: materials,
                  onEdit: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditProductBOMPage(
                          docId: docId,
                          productData: data,
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _BOMCard extends StatefulWidget {
  final String codeTail;
  final String title;
  final List<Map<String, dynamic>> materials;
  final VoidCallback onEdit;

  const _BOMCard({
    required this.codeTail,
    required this.title,
    required this.materials,
    required this.onEdit,
  });

  @override
  State<_BOMCard> createState() => _BOMCardState();
}

class _BOMCardState extends State<_BOMCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(BOMListPage._radius),
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: _pressed ? 0.98 : 1.0,
            duration: const Duration(milliseconds: 110),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(BOMListPage._radius),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [BOMListPage._cardTop, BOMListPage._cardBottom],
                ),
                border: Border.all(color: BOMListPage._cardBorder, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(_pressed ? 0.05 : 0.06),
                    blurRadius: _pressed ? 10 : 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CodeBadge(text: widget.codeTail),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (widget.materials.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: widget.materials.map((m) {
                                final n = m['name'] as String? ?? '';
                                final q = (m['quantity'] as num?) ?? 0;
                                final u = (m['unitDisplay'] ?? '') as String;
                                final qtyStr = q.toStringAsFixed(q % 1 == 0 ? 0 : 2);
                                return _Chip(
                                  u.isNotEmpty
                                      ? '$n × $qtyStr $u'
                                      : '$n × $qtyStr',
                                );
                              }).toList(),
                            )
                          else
                            const Text(
                              '尚未設定用料',
                              style: TextStyle(fontSize: 13, color: Colors.black54),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit),
                      color: BOMListPage._accent,
                      tooltip: '編輯',
                      onPressed: widget.onEdit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  final String text;
  const _CodeBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BOMListPage._accent.withOpacity(0.14),
            BOMListPage._accent.withOpacity(0.06),
          ],
        ),
        border: Border.all(
          color: BOMListPage._accent.withOpacity(0.20),
          width: 1,
        ),
      ),
      child: Text(
        text.isEmpty ? '—' : text,
        style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black87),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  const _Chip(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5FB),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE3EAF7)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12.5, color: Colors.black87),
      ),
    );
  }
}
