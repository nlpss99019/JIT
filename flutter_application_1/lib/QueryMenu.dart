import 'package:flutter/material.dart';
import 'package:flutter_application_1/ProductStockPage.dart';
import 'package:flutter_application_1/PurchaseHistoryPage.dart';
import 'package:flutter_application_1/stockpage.dart';
import 'package:flutter_application_1/SafetyAlertPage.dart';
import 'historystock.dart';
import 'historysales.dart';
import 'HistoryProductMadePage.dart';
import 'ExpiredPage.dart';
import 'DestroyedProductHistoryPage.dart'; // ✅ 新增：商品銷毀查詢頁

const Color _bgTop = Color(0xFFE8EEF6);
const Color _bgBottom = Color(0xFFF9FAFB);
const Color _cardTop = Color(0xFFFFFFFF);
const Color _cardBottom = Color(0xFFFAFAFC);
const Color _cardBorder = Color(0xFFE1E8F5);
const Color _accent = Color(0xFF3B82F6);
const double _radius = 20;
const Color _bgBody = _bgBottom;
const Color _iconBlue = _accent;
const Color _textMain = Color(0xFF222A41);

class QueryMenu extends StatelessWidget {
  const QueryMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBody,
      appBar: AppBar(
        title: const Text('查詢'),
        backgroundColor: _bgTop,
        foregroundColor: _textMain,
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
            Icons.search,
            '庫存查詢',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const InventoryQueryMenuPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.swap_horiz,
            '庫存異動查詢',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MovementQueryMenuPage()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _cardBorder),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cardTop, _cardBottom],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x145A6CEA),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: _iconBlue),
              const SizedBox(height: 14),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textMain,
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

class InventoryQueryMenuPage extends StatelessWidget {
  const InventoryQueryMenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBody,
      appBar: AppBar(
        title: const Text('庫存查詢'),
        backgroundColor: _bgTop,
        foregroundColor: _textMain,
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
            Icons.warehouse,
            '原物料庫存',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StockPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.inventory_2,
            '商品庫存',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProductStockPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.health_and_safety,
            '安全庫存查詢',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SafetyAlertPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.history,
            '過期查詢',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ExpiredPage()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _cardBorder),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cardTop, _cardBottom],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x145A6CEA),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: _iconBlue),
              const SizedBox(height: 14),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textMain,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MovementQueryMenuPage extends StatelessWidget {
  const MovementQueryMenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgBody,
      appBar: AppBar(
        title: const Text('庫存異動查詢'),
        backgroundColor: _bgTop,
        foregroundColor: _textMain,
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
            Icons.receipt_long,
            '採購紀錄',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PurchaseHistoryPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.build,
            '商品製作紀錄',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HistoryProductMadePage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.bar_chart,
            '銷貨紀錄',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => HistorySalesPage()),
            ),
          ),
          _buildIconButton(
            context,
            Icons.delete_forever,
            '商品銷毀查詢', // ✅ 新增按鈕
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DestroyedProductHistoryPage()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _cardBorder),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_cardTop, _cardBottom],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x145A6CEA),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: _iconBlue),
              const SizedBox(height: 14),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textMain,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}