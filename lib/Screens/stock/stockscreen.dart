import 'dart:io';
import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:warung_kita/Screens/stock/addproductscreen.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  final dbHelper = DatabaseHelper.instance;
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> filteredProducts = [];

  final TextEditingController searchController = TextEditingController();
  bool isLoading = true;
  bool showLowStockOnly = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final db = await dbHelper.database;
    final result = await db.query('products', orderBy: 'name ASC');

    if (!mounted) return;
    setState(() {
      products = result;
      isLoading = false;
    });
    _applyFilters();
  }

  Future<void> _applyFilters() async {
    var filtered = products;

    // Filter berdasarkan pencarian
    if (searchController.text.isNotEmpty) {
      final query = searchController.text.toLowerCase();
      filtered = filtered.where((product) {
        final name = product['name'].toString().toLowerCase();
        final barcode = product['barcode'].toString().toLowerCase();
        return name.contains(query) || barcode.contains(query);
      }).toList();
    }

    // Filter stok menipis - cek satuan dasar DAN satuan alternatif
    if (showLowStockOnly) {
      List<Map<String, dynamic>> lowStockProducts = [];

      for (var product in filtered) {
        bool isLowStock = false;

        final stock = (product['stock'] ?? 0.0) is int
            ? (product['stock'] as int).toDouble()
            : product['stock'] as double;
        final minStock = (product['min_stock'] ?? 0.0) is int
            ? (product['min_stock'] as int).toDouble()
            : product['min_stock'] as double;

        if (stock <= minStock && minStock > 0) {
          isLowStock = true;
        }

        if (!isLowStock) {
          final units = await dbHelper.getProductUnits(product['id']);
          for (var unit in units) {
            final unitStock = (unit['stock'] ?? 0.0) is int
                ? (unit['stock'] as int).toDouble()
                : unit['stock'] as double;
            final unitMinStock = (unit['min_stock'] ?? 0.0) is int
                ? (unit['min_stock'] as int).toDouble()
                : unit['min_stock'] as double;

            if (unitStock <= unitMinStock && unitMinStock > 0) {
              isLowStock = true;
              break;
            }
          }
        }

        if (isLowStock) {
          lowStockProducts.add(product);
        }
      }

      filtered = lowStockProducts;
    }

    if (!mounted) return;
    setState(() {
      filteredProducts = filtered;
    });
  }

  Future<void> _deleteProduct(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Konfirmasi Hapus',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
          ),
        ),
        content: Text(
          'Yakin ingin menghapus produk ini?',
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
                  onPress: () => Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FButton(
                  style: FButtonStyle.destructive(),
                  onPress: () => Navigator.pop(dialogContext, true),
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true) {
      final db = await dbHelper.database;
      await db.delete('products', where: 'id = ?', whereArgs: [id]);
      _loadProducts();
      if (mounted) {
        showWarungToast(
          context,
          title: 'Produk dihapus',
          description: 'Data produk berhasil dihapus dari stok.',
          type: WarungToastType.success,
        );
      }
    }
  }

  void _showProductDetails(Map<String, dynamic> product) async {
    final units = await dbHelper.getProductUnits(product['id']);
    if (!mounted) return;

    final formatCurrency = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            final baseStock = (product['stock'] ?? 0.0) is int
                ? (product['stock'] as int).toDouble()
                : product['stock'] as double;
            final baseMinStock = (product['min_stock'] ?? 0.0) is int
                ? (product['min_stock'] as int).toDouble()
                : product['min_stock'] as double;
            final isBaseLowStock = baseStock <= baseMinStock && baseMinStock > 0;

            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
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
                  const SizedBox(height: 20),

                  // Gambar Produk
                  if (product['image_path'] != null &&
                      product['image_path'].toString().isNotEmpty)
                    Center(
                      child: Container(
                        width: 112,
                        height: 112,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xFFF3F4F6),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.file(
                            File(product['image_path'].toString()),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              FIcons.package,
                              size: 44,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                        ),
                      ),
                    ),

                  Text(
                    product['name'],
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF09090B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Barcode: ${product['barcode']}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Satuan Dasar
                  Text(
                    'Satuan Dasar',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF09090B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isBaseLowStock
                          ? const Color(0xFFFFFBEB)
                          : const Color(0xFFF8F8FA),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              product['base_unit'],
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF09090B),
                              ),
                            ),
                            Text(
                              formatCurrency.format(product['base_price']),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFB7841E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Stok: ${_formatStock(baseStock)} • Min: ${_formatStock(baseMinStock)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color: isBaseLowStock
                                ? const Color(0xFFD97706)
                                : const Color(0xFF4B5563),
                            fontWeight: isBaseLowStock
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        if (isBaseLowStock) ...[
                          const SizedBox(height: 8),
                          _buildLowStockBadge(),
                        ],
                      ],
                    ),
                  ),

                  if (units.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Satuan Alternatif',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...units.map((unit) {
                      final unitImagePath = unit['image_path'];
                      final unitBarcode = unit['barcode'];
                      final unitStock = (unit['stock'] ?? 0.0) is int
                          ? (unit['stock'] as int).toDouble()
                          : unit['stock'] as double;
                      final unitMinStock = (unit['min_stock'] ?? 0.0) is int
                          ? (unit['min_stock'] as int).toDouble()
                          : unit['min_stock'] as double;
                      final isLowStock =
                          unitStock <= unitMinStock && unitMinStock > 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isLowStock
                              ? const Color(0xFFFFFBEB)
                              : const Color(0xFFF8F8FA),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            if (unitImagePath != null &&
                                unitImagePath.toString().isNotEmpty)
                              Container(
                                width: 46,
                                height: 46,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: Colors.white,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(unitImagePath.toString()),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      FIcons.package,
                                      size: 20,
                                      color: Color(0xFF9CA3AF),
                                    ),
                                  ),
                                ),
                              ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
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
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFFB7841E),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (unitBarcode != null &&
                                      unitBarcode.toString().isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Barcode: $unitBarcode',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: const Color(0xFF4B5563),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Stok: ${_formatStock(unitStock)} • Min: ${_formatStock(unitMinStock)}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      color: isLowStock
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF4B5563),
                                      fontWeight: isLowStock
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                  if (isLowStock) ...[
                                    const SizedBox(height: 6),
                                    _buildLowStockBadge(),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],

                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: FButton(
                          style: FButtonStyle.outline(),
                          prefix: const Icon(FIcons.pencil, size: 17),
                          onPress: () async {
                            Navigator.pop(sheetContext);
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    AddProductScreen(product: product),
                              ),
                            );
                            if (result == true) {
                              _loadProducts();
                            }
                          },
                          child: const Text('Edit'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FButton(
                          style: FButtonStyle.destructive(),
                          prefix: const Icon(FIcons.trash2, size: 17),
                          onPress: () {
                            Navigator.pop(sheetContext);
                            _deleteProduct(product['id']);
                          },
                          child: const Text('Hapus'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLowStockBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Stok Menipis',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          color: const Color(0xFFB45309),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _formatStock(dynamic stock) {
    if (stock == null) return '0';
    double stockValue = stock is int ? stock.toDouble() : stock as double;
    if (stockValue == stockValue.toInt()) {
      return stockValue.toInt().toString();
    }
    return stockValue.toString().replaceAll('.', ',');
  }

  Future<bool> _hasLowStock(Map<String, dynamic> product) async {
    final stock = (product['stock'] ?? 0.0) is int
        ? (product['stock'] as int).toDouble()
        : product['stock'] as double;
    final minStock = (product['min_stock'] ?? 0.0) is int
        ? (product['min_stock'] as int).toDouble()
        : product['min_stock'] as double;

    if (stock <= minStock && minStock > 0) {
      return true;
    }

    final units = await dbHelper.getProductUnits(product['id']);
    for (var unit in units) {
      final unitStock = (unit['stock'] ?? 0.0) is int
          ? (unit['stock'] as int).toDouble()
          : unit['stock'] as double;
      final unitMinStock = (unit['min_stock'] ?? 0.0) is int
          ? (unit['min_stock'] as int).toDouble()
          : unit['min_stock'] as double;

      if (unitStock <= unitMinStock && unitMinStock > 0) {
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final formatCurrency = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(FIcons.arrowLeft, color: Color(0xFF09090B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Stok Produk',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Search & Filter Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            color: Colors.white,
            child: Column(
              children: [
                FTextField(
                  controller: searchController,
                  hint: 'Cari nama produk atau barcode...',
                  onChange: (_) => _applyFilters(),
                  prefixBuilder: (context, style, states) => const Padding(
                    padding: EdgeInsetsDirectional.only(start: 14, end: 4),
                    child: Icon(
                      FIcons.search,
                      size: 18,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          showLowStockOnly = !showLowStockOnly;
                        });
                        _applyFilters();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: showLowStockOnly
                              ? const Color(0xFFFAF6EB)
                              : const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(10),
                          border: showLowStockOnly
                              ? Border.all(color: const Color(0xFFD9A638))
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              FIcons.triangleAlert,
                              size: 15,
                              color: showLowStockOnly
                                  ? const Color(0xFFB7841E)
                                  : const Color(0xFF4B5563),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Stok Menipis',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: showLowStockOnly
                                    ? const Color(0xFFB7841E)
                                    : const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${filteredProducts.length} produk',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Product List
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredProducts.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                FIcons.package,
                                size: 42,
                                color: Color(0xFF9CA3AF),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Belum ada produk',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF09090B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap tombol + untuk menambahkan produk baru',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadProducts,
                        color: const Color(0xFFD9A638),
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                          itemCount: filteredProducts.length,
                          itemBuilder: (context, index) {
                            final product = filteredProducts[index];
                            final stock = (product['stock'] ?? 0.0) is int
                                ? (product['stock'] as int).toDouble()
                                : product['stock'] as double;
                            final minStock = (product['min_stock'] ?? 0.0) is int
                                ? (product['min_stock'] as int).toDouble()
                                : product['min_stock'] as double;
                            final isBaseUnitLowStock =
                                stock <= minStock && minStock > 0;

                            return FutureBuilder<bool>(
                              future: _hasLowStock(product),
                              builder: (context, snapshot) {
                                final hasAnyLowStock =
                                    snapshot.data ?? isBaseUnitLowStock;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.03),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                    child: InkWell(
                                      onTap: () => _showProductDetails(product),
                                      borderRadius: BorderRadius.circular(16),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 50,
                                              height: 50,
                                              decoration: BoxDecoration(
                                                color: hasAnyLowStock
                                                    ? const Color(0xFFFAF6EB)
                                                    : const Color(0xFFF3F4F6),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: product['image_path'] !=
                                                          null &&
                                                      product['image_path']
                                                          .toString()
                                                          .isNotEmpty
                                                  ? ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12),
                                                      child: Image.file(
                                                        File(
                                                          product['image_path']
                                                              .toString(),
                                                        ),
                                                        fit: BoxFit.cover,
                                                        errorBuilder:
                                                            (_, __, ___) =>
                                                                Icon(
                                                          FIcons.package,
                                                          size: 22,
                                                          color: hasAnyLowStock
                                                              ? const Color(
                                                                  0xFFB7841E)
                                                              : const Color(
                                                                  0xFF18181B),
                                                        ),
                                                      ),
                                                    )
                                                  : Icon(
                                                      FIcons.package,
                                                      size: 22,
                                                      color: hasAnyLowStock
                                                          ? const Color(
                                                              0xFFB7841E)
                                                          : const Color(
                                                              0xFF18181B),
                                                    ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    product['name'],
                                                    style: GoogleFonts
                                                        .plusJakartaSans(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: const Color(
                                                          0xFF18181B),
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    '${_formatStock(stock)} ${product['base_unit']} • ${formatCurrency.format(product['base_price'])}',
                                                    style: GoogleFonts
                                                        .plusJakartaSans(
                                                      fontSize: 13,
                                                      color: const Color(
                                                          0xFF6B7280),
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  if (hasAnyLowStock) ...[
                                                    const SizedBox(height: 6),
                                                    _buildLowStockBadge(),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const Icon(
                                              FIcons.chevronRight,
                                              size: 18,
                                              color: Color(0xFF9CA3AF),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AddProductScreen(),
            ),
          );
          if (result == true) {
            _loadProducts();
          }
        },
        backgroundColor: const Color(0xFF09090B),
        foregroundColor: const Color(0xFFF2D06B),
        elevation: 3,
        icon: const Icon(FIcons.plus, size: 20),
        label: Text(
          'Tambah Produk',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
