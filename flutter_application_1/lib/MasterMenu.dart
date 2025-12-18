import 'package:flutter/material.dart';
import 'materiallist.dart';
import 'productlist.dart';
import 'BOMlist.dart';
import 'SupplierListPage.dart';

class MasterMenu extends StatelessWidget {
  const MasterMenu({super.key});

  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _cardRadius = 20;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: Colors.black87,
        elevation: 0,
        title: const Text('主檔資料管理', style: TextStyle(fontWeight: FontWeight.w600)),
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
        child: GridView.count(
          crossAxisCount: 2,
          padding: const EdgeInsets.all(20),
          mainAxisSpacing: 20,
          crossAxisSpacing: 20,
          childAspectRatio: 1.0, 
          children: [
            _MenuTile(
              icon: Icons.kitchen_rounded,
              title: '原物料主檔',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MaterialListPage()),
              ),
            ),
            _MenuTile(
              icon: Icons.shopping_bag_rounded,
              title: '商品主檔',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProductListPage()),
              ),
            ),
            _MenuTile(
              icon: Icons.list_alt_rounded,
              title: 'BOM表',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BOMListPage()),
              ),
            ),
            _MenuTile(
  icon: Icons.store_rounded,
  title: '供應商主檔',
  onTap: () => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const SupplierListPage()),
  ),
),

          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    const radius = MasterMenu._cardRadius;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1.0,
          duration: const Duration(milliseconds: 110),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [MasterMenu._cardTop, MasterMenu._cardBottom],
              ),
              border: Border.all(color: MasterMenu._cardBorder, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(_pressed ? 0.05 : 0.06),
                  blurRadius: _pressed ? 10 : 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, size: 40, color: MasterMenu._accent),
                    const SizedBox(height: 10),
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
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