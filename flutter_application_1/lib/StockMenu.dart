import 'package:flutter/material.dart';
import 'MakeProductPage.dart';
import 'sales.dart';
import 'addstock.dart';
import 'DestroyProductPage.dart';
import 'autoExpireService.dart'; 

class StockMenu extends StatefulWidget {
  const StockMenu({super.key});

  @override
  State<StockMenu> createState() => _StockMenuState();
}

class _StockMenuState extends State<StockMenu> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardTop = Color(0xFFFFFFFF);
  static const Color _cardBottom = Color(0xFFFAFAFC);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const double _radius = 20;

  @override
  void initState() {
    super.initState();
    _runAutoCheck(); 
  }

  Future<void> _runAutoCheck() async {
    try {
      await AutoExpireService.runAutoCheck();
      print('✅ 自動檢查完成（StockMenu 已執行）');
    } catch (e) {
      print('⚠️ 自動檢查發生錯誤：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        title: const Text('庫存異動管理'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 1.05,
        children: [
          _buildIconButton(
            context,
            Icons.inventory,
            '原物料庫存 / 採購',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddStockPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.check_box,
            '商品庫存 / 商品製作',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MakeProductPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.attach_money,
            '銷貨',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SalesPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.delete_forever,
            '商品庫存銷毀',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DestroyProductPage()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(_radius),
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cardTop, _cardBottom],
          ),
          border: Border.all(color: _cardBorder),
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x145A6CEA),
              blurRadius: 12,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: _accent),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF222A41),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
