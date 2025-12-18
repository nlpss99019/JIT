import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EditProductBOMPage extends StatefulWidget {
  final String docId;
  final Map<String, dynamic> productData;

  const EditProductBOMPage({
    super.key,
    required this.docId,
    required this.productData,
  });

  @override
  State<EditProductBOMPage> createState() => _EditProductBOMPageState();
}

class _EditProductBOMPageState extends State<EditProductBOMPage> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);

  List<Map<String, dynamic>> materialList = [];
  List<Map<String, dynamic>> allMaterials = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    materialList =
        List<Map<String, dynamic>>.from(widget.productData['materials'] ?? []);
    _loadAllMaterials();
  }

  Future<void> _loadAllMaterials() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('materials')
        .orderBy('name')
        .get();

    setState(() {
      allMaterials = snapshot.docs.map((d) {
        final data = d.data();
        return {
          'code': data['code'] ?? '',
          'name': data['name'] ?? '',
          'unitBig': data['unitBig'] ?? data['unit'] ?? '',
          'unitSmall': data['unitSmall'] ?? '',
          'unitCount': (data['unitCount'] ?? data['quantity'] ?? 1),
        };
      }).toList();
    });
  }

  BoxDecoration get _cardBox => BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardTop, _cardBottom],
        ),
        border: Border.all(color: _cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      );

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _cardBorder)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _cardBorder)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _accent, width: 1.6)),
      );

  void _addMaterial() {
    setState(() {
      materialList.add({'code': '', 'name': '', 'quantity': 1});
    });
  }

  /// 檢查 BOM 中是否有重複的原物料 code
  bool _hasDuplicateMaterialCodes() {
    final codes = materialList
        .map((m) => (m['code'] ?? '').toString())
        .where((c) => c.isNotEmpty)
        .toList();
    return codes.length != codes.toSet().length;
  }

  /// 儲存 BOM：自動補上 code / 單位 & 防止重複原物料
  Future<void> _saveBOM() async {
    setState(() => _saving = true);
    final uid = FirebaseAuth.instance.currentUser!.uid;

    // 先根據名稱 / 代碼，試著自動對應到 materials 裡的資料
    for (var i = 0; i < materialList.length; i++) {
      String name = (materialList[i]['name'] ?? '').toString().trim();
      String code = (materialList[i]['code'] ?? '').toString().trim();

      if (name.isEmpty) continue;

      Map<String, dynamic>? match;

      // 1) 先用 code 找
      if (code.isNotEmpty) {
        match = allMaterials.firstWhere(
          (m) => (m['code'] ?? '').toString().trim() == code,
          orElse: () => {},
        );
      }

      // 2) 再用「名稱完全相同」找
      if (match == null || match.isEmpty) {
        match = allMaterials.firstWhere(
          (m) => (m['name'] ?? '').toString().trim() == name,
          orElse: () => {},
        );
      }

      // 3) 最後用「名稱包含關鍵字」模糊比對（避免你只打部分名稱就失配）
      if (match == null || match.isEmpty) {
        match = allMaterials.firstWhere(
          (m) => (m['name'] ?? '')
              .toString()
              .toLowerCase()
              .contains(name.toLowerCase()),
          orElse: () => {},
        );
      }

      // 如果成功找到對應原物料，補齊欄位
      if (match != null && match.isNotEmpty) {
        materialList[i]['code'] = match['code'];
        materialList[i]['unitBig'] = match['unitBig'];
        materialList[i]['unitSmall'] = match['unitSmall'];
        materialList[i]['unitCount'] = match['unitCount'];
        materialList[i]['name'] = match['name']; // 名稱也同步成主檔版本
      }
    }

    // 自動補完之後，再檢查是否有重複 code
    if (_hasDuplicateMaterialCodes()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('同一個原物料在 BOM 中不可重複出現'),
          ),
        );
      }
      setState(() => _saving = false);
      return;
    }

    // 移除空白資料
    final cleaned = materialList
        .where((m) => (m['name'] ?? '').toString().trim().isNotEmpty)
        .toList();

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(widget.docId)
        .update({'materials': cleaned});

    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.pop(context);
  }

  Widget _materialCard(int index) {
    final item = materialList[index];
    final materialCode = (item['code'] ?? '').toString();
    final selectedMaterial = allMaterials.firstWhere(
      (m) => m['code'] == materialCode,
      orElse: () => {},
    );

    final unitBig = selectedMaterial['unitBig'] ?? '';
    final unitSmall = selectedMaterial['unitSmall'] ?? '';
    final unitCount = selectedMaterial['unitCount'] ?? 1;

    return Container(
      key: ValueKey(item['code'] ?? index),
      decoration: _cardBox,
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 原物料名稱輸入欄（Autocomplete）
          Expanded(
            flex: 5,
            child: Autocomplete<Map<String, dynamic>>(
              displayStringForOption: (opt) => opt['name'] ?? '',
              optionsBuilder: (TextEditingValue tev) {
                final q = tev.text.trim();

                // 把其他列已選過的原物料 code 收集起來
                final usedCodes = <String>{};
                for (int i = 0; i < materialList.length; i++) {
                  if (i == index) continue; // 自己這列不算
                  final c = (materialList[i]['code'] ?? '').toString();
                  if (c.isNotEmpty) usedCodes.add(c);
                }

                // 先過濾：只保留「尚未被其他列使用」的原物料
                Iterable<Map<String, dynamic>> source = allMaterials.where((m) {
                  final code = (m['code'] ?? '').toString();
                  if (code.isEmpty) return false;
                  if (usedCodes.contains(code)) return false;
                  return true;
                });

                // 再依照輸入關鍵字過濾
                if (q.isNotEmpty) {
                  final lower = q.toLowerCase();
                  source = source.where(
                    (m) =>
                        (m['name'] as String)
                            .toLowerCase()
                            .contains(lower) ||
                        (m['code'] as String)
                            .toLowerCase()
                            .contains(lower),
                  );
                }

                return source;
              },
              onSelected: (sel) {
                setState(() {
                  materialList[index] = {
                    'code': sel['code'],
                    'name': sel['name'],
                    'quantity': item['quantity'] ?? 1,
                    'unitBig': sel['unitBig'],
                    'unitSmall': sel['unitSmall'],
                    'unitCount': sel['unitCount'],
                  };
                });
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                if ((controller.text.isEmpty) &&
                    (item['name'] ?? '').toString().isNotEmpty) {
                  controller.text = item['name'];
                }
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: _dec('原物料名稱', hint: '可輸入名稱或代號搜尋'),
                  onChanged: (v) => materialList[index]['name'] = v,
                );
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxHeight: 260, minWidth: 280),
                      child: ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: options.length,
                        separatorBuilder: (_, __) => const Divider(height: 0),
                        itemBuilder: (context, i) {
                          final opt = options.elementAt(i);
                          final uBig = opt['unitBig'] ?? '';
                          final uSmall = opt['unitSmall'] ?? '';
                          return ListTile(
                            dense: true,
                            title: Text(opt['name'] ?? ''),
                            subtitle: Text(
                              '${opt['code'] ?? ''}（${uBig.isNotEmpty ? uBig : '單位'}${uSmall.isNotEmpty ? " / 小單位 $uSmall" : ""}）',
                              style: const TextStyle(color: Colors.black54),
                            ),
                            onTap: () => onSelected(opt),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),

          // 份數輸入欄
          Expanded(
            flex: 3,
            child: TextFormField(
              initialValue: '${item['quantity'] ?? 1}',
              textAlign: TextAlign.center,
              decoration: _dec('份數').copyWith(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              keyboardType: const TextInputType.numberWithOptions(),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (v) {
                final n = int.tryParse(v);
                setState(() => materialList[index]['quantity'] =
                    (n == null || n <= 0) ? 1 : n);
              },
            ),
          ),

          // 刪除按鈕
          IconButton(
            tooltip: '移除',
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              setState(() {
                materialList.removeAt(index);
              });
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title: Text(
          '編輯 ${widget.productData['name']} 的 BOM',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE6EBF4)),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_bgTop, _bgBottom],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            ...List.generate(materialList.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _materialCard(index),
              );
            }),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('新增原物料'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: const BorderSide(color: _accent),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
                onPressed: _addMaterial,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveBOM,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        '儲存 BOM',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
