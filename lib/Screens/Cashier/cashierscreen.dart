import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:warung_kita/Screens/Cashier/checkoutscreen.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/services/printer_service.dart';
import 'package:warung_kita/utils/motion_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class CashierScreen extends StatefulWidget {
  final bool editMode;
  final int? transactionId;
  final List<Map<String, dynamic>>? existingCart;

  const CashierScreen({
    super.key,
    this.editMode = false,
    this.transactionId,
    this.existingCart,
  });

  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  final dbHelper = DatabaseHelper.instance;
  final printerService = PrinterService();
  final formatCurrency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  List<Map<String, dynamic>> cart = [];
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> filteredProducts = [];

  final TextEditingController searchController = TextEditingController();
  int totalAmount = 0;
  bool isLoading = false;
  int? dailyTransactionNumber;

  @override
  void initState() {
    super.initState();
    _loadProducts();

    if (widget.editMode && widget.existingCart != null) {
      _loadExistingCart();
      _loadDailyNumber();
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDailyNumber() async {
    if (widget.transactionId != null) {
      final number = await _getDailyTransactionNumber(widget.transactionId!);
      if (!mounted) return;
      setState(() {
        dailyTransactionNumber = number;
      });
    }
  }

  void _loadExistingCart() {
    setState(() {
      cart = widget.existingCart!.map((item) {
        return {
          'id': item['product_id'],
          'name': item['name'],
          'price': item['price'],
          'qty': item['quantity'],
          'unit': item['unit_name'] ?? item['unit'] ?? 'pcs',
        };
      }).toList();
      _calculateTotal();
    });
  }

  Future<int> _getDailyTransactionNumber(int transactionId) async {
    final db = await dbHelper.database;
    final trxResult = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
    );

    if (trxResult.isEmpty) return transactionId;

    String transactionDate = DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime.parse(trxResult.first['created_at'].toString()));

    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as count FROM transactions
      WHERE DATE(created_at) = ? AND id <= ?
      ORDER BY created_at ASC
    ''',
      [transactionDate, transactionId],
    );

    return result.first['count'] as int;
  }

  Future<void> _loadProducts() async {
    setState(() => isLoading = true);
    final db = await dbHelper.database;
    final result = await db.query('products', orderBy: 'name ASC');

    if (!mounted) return;
    setState(() {
      products = result;
      filteredProducts = result;
      isLoading = false;
    });
  }

  void _filterProducts(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredProducts = products;
      } else {
        filteredProducts = products.where((product) {
          final name = product['name'].toString().toLowerCase();
          final barcode = product['barcode'].toString().toLowerCase();
          return name.contains(query.toLowerCase()) ||
              barcode.contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  Future<void> _scanBarcode() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
    );

    if (result != null && result is String) {
      final product = products.firstWhere(
        (p) => p['barcode'] == result,
        orElse: () => {},
      );

      if (product.isNotEmpty) {
        _showUnitSelectionDialog(product);
        return;
      }

      final db = await dbHelper.database;
      final unitResult = await db.rawQuery(
        '''
        SELECT pu.*, p.id as product_id, p.name as product_name, 
               p.base_unit, p.base_price, p.image_path as product_image
        FROM product_units pu
        JOIN products p ON pu.product_id = p.id
        WHERE pu.barcode = ?
        ''',
        [result],
      );

      if (unitResult.isNotEmpty) {
        final unitData = unitResult.first;
        final productData = {
          'id': unitData['product_id'],
          'name': unitData['product_name'],
          'base_unit': unitData['base_unit'],
          'base_price': unitData['base_price'],
          'image_path': unitData['product_image'],
        };

        final selectedUnit = {
          'unit_name': unitData['unit_name'],
          'price': unitData['price'],
          'is_base': false,
          'image_path': unitData['image_path'],
        };

        _showQuantityDialog(productData, selectedUnit);
      } else {
        if (mounted) {
          showWarungToast(
            context,
            title: 'Barcode tidak ditemukan',
            description: 'Pastikan produk sudah terdaftar di stok.',
            type: WarungToastType.error,
          );
        }
      }
    }
  }

  Future<void> _showUnitSelectionDialog(Map<String, dynamic> product) async {
    final units = await dbHelper.getProductUnits(product['id']);

    final List<Map<String, dynamic>> unitOptions = [
      {
        'unit_name': product['base_unit'],
        'price': product['base_price'],
        'is_base': true,
        'image_path': product['image_path'],
      },
      ...units.map((u) => {...u, 'is_base': false}),
    ];

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Pilih Satuan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF09090B),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                product['name'],
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: const Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 16),
              ...unitOptions.map((unit) {
                final unitImagePath = unit['image_path'];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F7F9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showQuantityDialog(product, unit);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: unitImagePath != null &&
                                      unitImagePath.toString().isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.file(
                                        File(unitImagePath.toString()),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(
                                          FIcons.package,
                                          size: 20,
                                          color: Color(0xFF09090B),
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      FIcons.package,
                                      size: 20,
                                      color: Color(0xFF09090B),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    unit['unit_name'],
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF09090B),
                                    ),
                                  ),
                                  Text(
                                    formatCurrency.format(unit['price']),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFB7841E),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (unit['is_base'] == true)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFAF6EB),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Dasar',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    color: const Color(0xFFB7841E),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  InputDecoration _qtyInputDecoration() {
    return InputDecoration(
      labelText: 'Jumlah (koma untuk desimal)',
      hintText: 'Contoh: 5 atau 2,5',
      labelStyle: GoogleFonts.plusJakartaSans(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF374151),
      ),
      hintStyle: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        color: const Color(0xFF6B7280),
      ),
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD9A638), width: 1.8),
      ),
    );
  }

  void _showQuantityDialog(
    Map<String, dynamic> product,
    Map<String, dynamic> selectedUnit,
  ) {
    final qtyController = TextEditingController(text: '1');

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Jumlah Pembelian',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF09090B),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${product['name']} (${selectedUnit['unit_name']})',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: qtyController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                ],
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF09090B),
                ),
                decoration: _qtyInputDecoration(),
                autofocus: true,
              ),
            ],
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: FButton(
                    style: FButtonStyle.outline(),
                    onPress: () => Navigator.pop(dialogContext),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FButton(
                    onPress: () {
                      final qty = double.tryParse(
                        qtyController.text.replaceAll(',', '.'),
                      );
                      if (qty != null && qty > 0) {
                        _addToCart(product, selectedUnit, qty);
                        Navigator.pop(dialogContext);
                      }
                    },
                    child: const Text('Tambah'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _showEditQuantityDialog(Map<String, dynamic> item, int index) {
    final currentQty = item['qty'] is int
        ? (item['qty'] as int).toDouble()
        : item['qty'] as double;
    final qtyText = currentQty % 1 == 0
        ? currentQty.toInt().toString()
        : currentQty.toString().replaceAll('.', ',');
    final qtyController = TextEditingController(text: qtyText);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Edit Jumlah',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF09090B),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item['name']} (${item['unit']})',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: qtyController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                ],
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF09090B),
                ),
                decoration: _qtyInputDecoration(),
                autofocus: true,
              ),
            ],
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: FButton(
                    style: FButtonStyle.outline(),
                    onPress: () => Navigator.pop(dialogContext),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FButton(
                    onPress: () {
                      final qty = double.tryParse(
                        qtyController.text.replaceAll(',', '.'),
                      );
                      if (qty != null && qty > 0) {
                        setState(() {
                          cart[index]['qty'] = qty;
                          _calculateTotal();
                        });
                        Navigator.pop(dialogContext);
                      }
                    },
                    child: const Text('Update'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _addToCart(
    Map<String, dynamic> product,
    Map<String, dynamic> unit,
    double qty,
  ) {
    final existingIndex = cart.indexWhere(
      (item) =>
          item['id'] == product['id'] && item['unit'] == unit['unit_name'],
    );

    setState(() {
      if (existingIndex >= 0) {
        cart[existingIndex]['qty'] += qty;
      } else {
        cart.add({
          'id': product['id'],
          'name': product['name'],
          'price': unit['price'],
          'qty': qty,
          'unit': unit['unit_name'],
        });
      }
      _calculateTotal();
    });

    showWarungToast(
      context,
      title: 'Ditambahkan ke keranjang',
      description: '${product['name']} (${unit['unit_name']})',
      type: WarungToastType.success,
      duration: const Duration(seconds: 2),
    );
  }

  void _calculateTotal() {
    int total = 0;
    for (var item in cart) {
      final price = (item['price'] as int).toDouble();
      final qty = item['qty'] is int
          ? (item['qty'] as int).toDouble()
          : item['qty'] as double;
      total += (price * qty).round();
    }
    setState(() {
      totalAmount = total;
    });
  }

  void _clearCart() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Kosongkan Keranjang?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
          ),
        ),
        content: Text(
          'Semua item di keranjang akan dihapus.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            color: const Color(0xFF4B5563),
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: FButton(
                  style: FButtonStyle.outline(),
                  onPress: () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FButton(
                  style: FButtonStyle.destructive(),
                  onPress: () {
                    setState(() {
                      cart.clear();
                      _calculateTotal();
                    });
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Kosongkan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int _getCrossAxisCount(BuildContext context, {bool isSplit = false}) {
    final width = MediaQuery.of(context).size.width;
    final gridWidth = isSplit ? width - 360 : width;
    if (gridWidth > 1000) return 4;
    if (gridWidth > 650) return 3;
    return 2;
  }

  Widget _buildProductGrid(BuildContext context, {bool isSplit = false}) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (filteredProducts.isEmpty) {
      return Center(
        child: Text(
          'Produk tidak ditemukan',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF4B5563),
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _getCrossAxisCount(context, isSplit: isSplit),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.78,
      ),
      itemCount: filteredProducts.length,
      itemBuilder: (context, index) {
        final product = filteredProducts[index];
        final imagePath = product['image_path'];

        return WarungPressScale(
          haptic: true,
          child: Container(
            decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E5EA)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: () => _showUnitSelectionDialog(product),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: imagePath != null &&
                                imagePath.toString().isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(imagePath.toString()),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    FIcons.package,
                                    size: 36,
                                    color: Color(0xFF09090B),
                                  ),
                                ),
                              )
                            : const Icon(
                                FIcons.package,
                                size: 36,
                                color: Color(0xFF09090B),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product['name'],
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatCurrency.format(product['base_price']),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFB7841E),
                      ),
                    ),
                    Text(
                      'per ${product['base_unit']}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  Widget _buildCartPanel(BuildContext context, {bool isSidePanel = false}) {
    return Container(
      width: isSidePanel ? 350 : double.infinity,
      constraints: isSidePanel
          ? null
          : BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.45,
            ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: isSidePanel
            ? null
            : const BorderRadius.vertical(top: Radius.circular(22)),
        border: isSidePanel
            ? const Border(left: BorderSide(color: Color(0xFFE2E5EA)))
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: isSidePanel ? const Offset(-4, 0) : const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: isSidePanel ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      FIcons.shoppingCart,
                      color: Color(0xFF09090B),
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Keranjang Belanja',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                  ],
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: Tween<double>(begin: 0.86, end: 1.0).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutBack,
                      ),
                    ),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Container(
                    key: ValueKey<int>(cart.length),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF09090B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${cart.length} item',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFF2D06B),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          if (cart.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      FIcons.shoppingCart,
                      size: 40,
                      color: Color(0xFF9CA3AF),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Keranjang masih kosong',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Flexible(
              fit: isSidePanel ? FlexFit.tight : FlexFit.loose,
              child: ListView.separated(
                shrinkWrap: !isSidePanel,
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: cart.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  color: Color(0xFFF3F4F6),
                ),
                itemBuilder: (context, index) {
                  final item = cart[index];
                  final qty = item['qty'] is int
                      ? (item['qty'] as int).toDouble()
                      : item['qty'] as double;
                  final price = (item['price'] as int).toDouble();
                  final subtotal = (price * qty).round();

                  final qtyText = qty % 1 == 0
                      ? qty.toInt().toString()
                      : qty.toString().replaceAll('.', ',');

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['name'],
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF09090B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${formatCurrency.format(price)} / ${item['unit']}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: const Color(0xFF4B5563),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                formatCurrency.format(subtotal),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFB7841E),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      setState(() {
                                        if (qty > 1) {
                                          cart[index]['qty'] = qty - 1;
                                        } else if (qty > 0.1) {
                                          final newQty = (qty * 10 - 1) / 10;
                                          cart[index]['qty'] =
                                              newQty > 0 ? newQty : 0.1;
                                        }
                                        _calculateTotal();
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: Icon(
                                        FIcons.minus,
                                        size: 15,
                                        color: Color(0xFF09090B),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () =>
                                        _showEditQuantityDialog(item, index),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        qtyText,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF09090B),
                                        ),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      setState(() {
                                        if (qty >= 1) {
                                          cart[index]['qty'] = qty + 1;
                                        } else {
                                          cart[index]['qty'] =
                                              (qty * 10 + 1) / 10;
                                        }
                                        _calculateTotal();
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: Icon(
                                        FIcons.plus,
                                        size: 15,
                                        color: Color(0xFF09090B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: () {
                                final removedName = item['name'];
                                setState(() {
                                  cart.removeAt(index);
                                  _calculateTotal();
                                });
                                showWarungToast(
                                  context,
                                  title: 'Item dihapus',
                                  description:
                                      '$removedName dihapus dari keranjang.',
                                  type: WarungToastType.info,
                                  duration: const Duration(seconds: 2),
                                );
                              },
                              icon: const Icon(
                                FIcons.trash2,
                                color: Color(0xFFDC2626),
                                size: 18,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xFFE5E7EB), width: 1.5),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Belanja',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                    Text(
                      formatCurrency.format(totalAmount),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                WarungPressScale(
                  haptic: true,
                  enabled: cart.isNotEmpty,
                  child: FButton(
                    onPress: cart.isEmpty
                        ? null
                        : () async {
                            final result = await Navigator.push(
                              context,
                              WarungParallaxRoute(
                                beginOffset: const Offset(0, 0.25),
                                builder: (context) => CheckoutScreen(
                                  cart: cart,
                                  totalAmount: totalAmount,
                                  editMode: widget.editMode,
                                  transactionId: widget.transactionId,
                                  dailyNumber: dailyTransactionNumber,
                                ),
                              ),
                            );

                            if (result == true && context.mounted) {
                              if (widget.editMode) {
                                Navigator.pop(context, true);
                              } else {
                                setState(() {
                                  cart.clear();
                                  _calculateTotal();
                                });
                                showWarungToast(
                                  context,
                                  title: 'Transaksi selesai!',
                                  description: 'Siap untuk transaksi baru.',
                                  type: WarungToastType.success,
                                );
                              }
                            }
                          },
                    prefix: const Icon(
                      FIcons.creditCard,
                      size: 19,
                      color: Color(0xFFF2D06B),
                    ),
                    child: Text(
                      widget.editMode ? 'Update Pembelian' : 'Checkout',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWideTablet = MediaQuery.of(context).size.width >= 780;

    return Scaffold(
      backgroundColor: const Color(0xFFE8EBEF),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(FIcons.arrowLeft, color: Color(0xFF09090B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.editMode ? 'Edit Pembelian' : 'Kasir',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          if (cart.isNotEmpty)
            IconButton(
              icon: const Icon(FIcons.trash2, color: Color(0xFFDC2626)),
              onPressed: _clearCart,
              tooltip: 'Kosongkan Keranjang',
            ),
        ],
      ),
      body: isWideTablet
          ? Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: FTextField(
                                controller: searchController,
                                hint: 'Cari produk atau barcode...',
                                onChange: _filterProducts,
                                prefixBuilder: (context, style, states) =>
                                    const Padding(
                                  padding: EdgeInsetsDirectional.only(
                                      start: 14, end: 4),
                                  child: Icon(
                                    FIcons.search,
                                    size: 18,
                                    color: Color(0xFF4B5563),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Material(
                              color: const Color(0xFF09090B),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _scanBarcode,
                                child: const Padding(
                                  padding: EdgeInsets.all(15),
                                  child: Icon(
                                    FIcons.scanBarcode,
                                    color: Color(0xFFF2D06B),
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(child: _buildProductGrid(context, isSplit: true)),
                    ],
                  ),
                ),
                _buildCartPanel(context, isSidePanel: true),
              ],
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: FTextField(
                          controller: searchController,
                          hint: 'Cari produk atau barcode...',
                          onChange: _filterProducts,
                          prefixBuilder: (context, style, states) =>
                              const Padding(
                            padding: EdgeInsetsDirectional.only(
                                start: 14, end: 4),
                            child: Icon(
                              FIcons.search,
                              size: 18,
                              color: Color(0xFF4B5563),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: const Color(0xFF09090B),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _scanBarcode,
                          child: const Padding(
                            padding: EdgeInsets.all(15),
                            child: Icon(
                              FIcons.scanBarcode,
                              color: Color(0xFFF2D06B),
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildProductGrid(context)),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: cart.isNotEmpty
                      ? _buildCartPanel(context)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
    );
  }
}

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  bool _isScanned = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF09090B),
        leading: IconButton(
          icon: const Icon(FIcons.arrowLeft, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Scan Barcode',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: MobileScanner(
        onDetect: (capture) {
          if (_isScanned) return;
          final List<Barcode> barcodes = capture.barcodes;
          for (final barcode in barcodes) {
            final value = barcode.rawValue;
            if (value != null && value.isNotEmpty) {
              _isScanned = true;
              Navigator.pop(context, value);
              return;
            }
          }
        },
      ),
    );
  }
}
