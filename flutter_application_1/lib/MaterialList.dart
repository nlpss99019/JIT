import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'addMaterial.dart';
import 'edit_material.dart';

class MaterialListPage extends StatelessWidget {
  const MaterialListPage({super.key});
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  // 🔹 分類碼對應顯示名稱（跟 AddMaterialPage 那邊保持一致）
  static const Map<String, String> _categoryNames = {
    'MT': '麵包／主食類',
    'EG': '蛋類',
    'MK': '肉類／蛋白類',
    'VG': '蔬菜類',
    'SC': '醬料類',
    'SP': '調味料／香料類',
    'DP': '飲料／奶製品類',
    'PK': '包材／耗材類',
    'FR': '冷凍／加工食材類',
  };

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final materialsRef = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title:
            const Text('原物料主檔資料', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '新增原物料',
            color: _accent,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddMaterialPage()),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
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
          // 暫時仍用 code 排序，分類會依照 code 的前半段自然群聚
          stream: materialsRef.orderBy('code').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return const Center(
                child:
                    Text('尚無原物料資料', style: TextStyle(color: Colors.black54)),
              );
            }

            // 🔹 轉成帶分類區塊的 widget 清單
            final List<Widget> children = [];
            String? lastCategory;

            for (final doc in docs) {
              final data = doc.data() as Map<String, dynamic>;
              final docId = doc.id;

              final code = (data['code'] ?? '').toString();
              final name = (data['name'] ?? '').toString();
              final unitBig =
                  (data['unitBig'] ?? data['unit'] ?? '').toString();
              final unitSmall = (data['unitSmall'] ?? '').toString();
              final factory = (data['factory'] ?? '').toString();
              final qty = int.tryParse(
                      '${data['unitCount'] ?? data['quantity'] ?? 0}') ??
                  0;
              final note = (data['note'] ?? '').toString();
              final safeStock =
                  int.tryParse('${data['safeStock'] ?? 0}') ?? 0;

              // 🔹 取得分類碼：優先吃 categoryCode，沒有就從 code 前半段推回去
              String categoryCode = (data['categoryCode'] ?? '').toString();
              if (categoryCode.isEmpty && code.contains('-')) {
                categoryCode = code.split('-').first;
              }

              // 🔹 左側標籤顯示的字：這裡改成「完整 code」，不再砍掉第一個字元
              final codeTail = code;

              final showEquation = unitBig.isNotEmpty && qty > 0;

              // 🔹 如果分類跟上一筆不同，插入一個「分類標題」區塊
              if (categoryCode.isNotEmpty && categoryCode != lastCategory) {
                lastCategory = categoryCode;

                final catName = _categoryNames[categoryCode];
                final headerText =
                    catName == null ? categoryCode : '$categoryCode · $catName';

                children.add(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text(
                      headerText,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                );
              }

              // 🔹 原本的卡片
              children.add(
                _MaterialCard(
                  codeTail: codeTail,
                  title: '$code - $name',
                  unit: unitBig,
                  vendor: factory,
                  qty: qty,
                  note: note,
                  safeStock: safeStock,
                  subUnit: unitSmall,
                  equation: showEquation
                      ? '1 $unitBig = $qty ${unitSmall.isEmpty ? "（小單位）" : unitSmall}'
                      : null,
                  onEdit: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            EditMaterialPage(docId: docId, data: data),
                      ),
                    );
                  },
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
              children: children,
            );
          },
        ),
      ),
    );
  }
}

class _MaterialCard extends StatefulWidget {
  final String codeTail;
  final String title;
  final String unit;
  final String vendor;
  final int qty;
  final String note;
  final int safeStock;
  final String subUnit;
  final String? equation;
  final VoidCallback onEdit;

  const _MaterialCard({
    required this.codeTail,
    required this.title,
    required this.unit,
    required this.vendor,
    required this.qty,
    required this.note,
    required this.safeStock,
    required this.subUnit,
    required this.onEdit,
    this.equation,
  });

  @override
  State<_MaterialCard> createState() => _MaterialCardState();
}

class _MaterialCardState extends State<_MaterialCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(MaterialListPage._radius),
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: _pressed ? 0.98 : 1.0,
            duration: const Duration(milliseconds: 110),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(MaterialListPage._radius),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [MaterialListPage._cardTop, MaterialListPage._cardBottom],
                ),
                border:
                    Border.all(color: MaterialListPage._cardBorder, width: 1),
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
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _Chip('單位：${widget.unit.isEmpty ? '—' : widget.unit}'),
                              _Chip('供應商：${widget.vendor.isEmpty ? '—' : widget.vendor}'),
                              _Chip('份量：${widget.qty}'),
                            ],
                          ),
                          if (widget.note.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              '備註：${widget.note}',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.black54),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  size: 20, color: Colors.amber.shade700),
                              const SizedBox(width: 6),
                              Text(
                                '安全庫存：${widget.safeStock}',
                                style: const TextStyle(
                                    fontSize: 14, color: Colors.black87),
                              ),
                            ],
                          ),
                          if (widget.equation != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              widget.equation!,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black54),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit,
                          color: MaterialListPage._accent),
                      onPressed: widget.onEdit,
                      tooltip: '編輯',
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
    // ✅ 跟商品主檔一樣的膠囊標籤
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16), // 圓角方形標籤
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            MaterialListPage._accent.withOpacity(0.16),
            MaterialListPage._accent.withOpacity(0.06),
          ],
        ),
        border: Border.all(
          color: MaterialListPage._accent.withOpacity(0.22),
          width: 1,
        ),
      ),
      child: Text(
        text.isEmpty ? '—' : text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis, // 太長就… 不會擠出圈外
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Colors.black87,
          fontSize: 14,
        ),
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
