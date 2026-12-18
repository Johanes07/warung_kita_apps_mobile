import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class CurrencyInputFormatter extends TextInputFormatter {
  final NumberFormat _formatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: '',
    decimalDigits: 0,
  );

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    String digitsOnly = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return newValue.copyWith(text: '');
    }
    final formatted = _formatter.format(int.parse(digitsOnly));

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class AddProductScreen extends StatefulWidget {
  final Map<String, dynamic>? product;

  const AddProductScreen({super.key, this.product});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final dbHelper = DatabaseHelper.instance;
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  final TextEditingController barcodeController = TextEditingController();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController basePriceController = TextEditingController();
  final TextEditingController baseUnitController = TextEditingController();
  final TextEditingController stockController = TextEditingController();
  final TextEditingController minStockController = TextEditingController();

  List<Map<String, dynamic>> alternativeUnits = [];
  bool isSaving = false;
  bool isEdit = false;
  String? imagePath;

  String _formatNumber(dynamic number) {
    if (number == null) return '0';
    final double value = number is int ? number.toDouble() : number as double;
    return value % 1 == 0
        ? value.toInt().toString()
        : value.toString().replaceAll('.', ',');
  }

  @override
  void initState() {
    super.initState();
    if (widget.product != null) {
      isEdit = true;
      _loadProductData();
    }
  }

  Future<void> _loadProductData() async {
    final product = widget.product!;
    barcodeController.text = product['barcode'] ?? '';
    nameController.text = product['name'] ?? '';
    basePriceController.text = NumberFormat(
      '#,###',
      'id_ID',
    ).format(product['base_price'] ?? 0);
    baseUnitController.text = product['base_unit'] ?? '';
    imagePath = product['image_path'];

    double stock = (product['stock'] ?? 0.0) is int
        ? (product['stock'] as int).toDouble()
        : product['stock'] as double;
    stockController.text = stock % 1 == 0
        ? stock.toInt().toString()
        : stock.toString().replaceAll('.', ',');

    double minStock = (product['min_stock'] ?? 0.0) is int
        ? (product['min_stock'] as int).toDouble()
        : product['min_stock'] as double;
    minStockController.text = minStock % 1 == 0
        ? minStock.toInt().toString()
        : minStock.toString().replaceAll('.', ',');

    final units = await dbHelper.getProductUnits(product['id']);
    if (!mounted) return;
    setState(() {
      alternativeUnits = units
          .map((unit) => Map<String, dynamic>.from(unit))
          .toList();
    });
  }

  @override
  void dispose() {
    barcodeController.dispose();
    nameController.dispose();
    basePriceController.dispose();
    baseUnitController.dispose();
    stockController.dispose();
    minStockController.dispose();
    super.dispose();
  }

  InputDecoration _softInputDecoration({
    String? labelText,
    String? hintText,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixText: prefixText,
      labelStyle: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF374151),
      ),
      hintStyle: GoogleFonts.plusJakartaSans(
        fontSize: 14.5,
        color: const Color(0xFF6B7280),
      ),
      filled: true,
      fillColor: const Color(0xFFF3F4F6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFD9A638), width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.6),
      ),
    );
  }

  Future<ImageSource?> _showImageSourceDialog() {
    return showDialog<ImageSource>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Pilih Sumber Gambar',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF18181B),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSourceTile(
              icon: FIcons.camera,
              label: 'Kamera',
              onTap: () => Navigator.pop(dialogContext, ImageSource.camera),
            ),
            const SizedBox(height: 8),
            _buildSourceTile(
              icon: FIcons.image,
              label: 'Galeri',
              onTap: () => Navigator.pop(dialogContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF8F8FA),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF18181B)),
              const SizedBox(width: 12),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF18181B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage({ImageSource? source}) async {
    try {
      ImageSource? selectedSource = source ?? await _showImageSourceDialog();
      if (selectedSource == null) return;

      final XFile? image = await _picker.pickImage(
        source: selectedSource,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (image != null) {
        final appDir = await getApplicationDocumentsDirectory();
        final fileName =
            '${DateTime.now().millisecondsSinceEpoch}${path.extension(image.path)}';
        final savedImage = await File(
          image.path,
        ).copy('${appDir.path}/$fileName');

        setState(() {
          imagePath = savedImage.path;
        });
      }
    } catch (e) {
      if (mounted) {
        showWarungToast(
          context,
          title: 'Gagal memilih gambar',
          description: '$e',
          type: WarungToastType.error,
        );
      }
    }
  }

  Future<void> _scanBarcode() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
    );

    if (result != null && result is String) {
      setState(() {
        barcodeController.text = result;
      });
    }
  }

  void _addAlternativeUnit() {
    _showAlternativeUnitDialog();
  }

  void _editAlternativeUnit(int index) {
    final unit = alternativeUnits[index];

    final stock = unit['stock'] ?? 0.0;
    final stockText = stock % 1 == 0
        ? stock.toInt().toString()
        : stock.toString().replaceAll('.', ',');

    final minStock = unit['min_stock'] ?? 0.0;
    final minStockText = minStock % 1 == 0
        ? minStock.toInt().toString()
        : minStock.toString().replaceAll('.', ',');

    _showAlternativeUnitDialog(
      index: index,
      initialUnitName: unit['unit_name'],
      initialBarcode: unit['barcode'],
      initialPrice: NumberFormat('#,###', 'id_ID').format(unit['price']),
      initialStock: stockText,
      initialMinStock: minStockText,
      initialImagePath: unit['image_path'],
    );
  }

  void _showAlternativeUnitDialog({
    int? index,
    String? initialUnitName,
    String? initialBarcode,
    String? initialPrice,
    String? initialStock,
    String? initialMinStock,
    String? initialImagePath,
  }) {
    final isEditUnit = index != null;

    showDialog(
      context: context,
      builder: (dialogContext) {
        final unitNameController = TextEditingController(text: initialUnitName);
        final unitBarcodeController =
            TextEditingController(text: initialBarcode);
        final priceController = TextEditingController(text: initialPrice);
        final unitStockController = TextEditingController(text: initialStock);
        final unitMinStockController =
            TextEditingController(text: initialMinStock);
        String? unitImagePath = initialImagePath;

        return StatefulBuilder(
          builder: (sbContext, setDialogState) {
            Future<void> pickUnitImage({ImageSource? source}) async {
              try {
                ImageSource? selectedSource =
                    source ?? await _showImageSourceDialog();
                if (selectedSource == null) return;

                final XFile? image = await _picker.pickImage(
                  source: selectedSource,
                  maxWidth: 800,
                  maxHeight: 800,
                  imageQuality: 85,
                );

                if (image != null) {
                  final appDir = await getApplicationDocumentsDirectory();
                  final fileName =
                      '${DateTime.now().millisecondsSinceEpoch}${path.extension(image.path)}';
                  final savedImage = await File(
                    image.path,
                  ).copy('${appDir.path}/$fileName');

                  setDialogState(() {
                    unitImagePath = savedImage.path;
                  });
                }
              } catch (e) {
                if (mounted) {
                  showWarungToast(
                    context,
                    title: 'Gagal memilih gambar',
                    description: '$e',
                    type: WarungToastType.error,
                  );
                }
              }
            }

            Future<void> scanUnitBarcode() async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BarcodeScannerScreen(),
                ),
              );

              if (result != null && result is String) {
                setDialogState(() {
                  unitBarcodeController.text = result;
                });
              }
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                isEditUnit
                    ? 'Edit Satuan Alternatif'
                    : 'Tambah Satuan Alternatif',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF18181B),
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () => pickUnitImage(),
                      child: Container(
                        width: 96,
                        height: 96,
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: unitImagePath != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.file(
                                  File(unitImagePath!),
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    FIcons.imagePlus,
                                    size: 28,
                                    color: Color(0xFF9CA3AF),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Pilih gambar',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      color: const Color(0xFF4B5563),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    if (unitImagePath != null)
                      TextButton.icon(
                        onPressed: () {
                          setDialogState(() {
                            unitImagePath = null;
                          });
                        },
                        icon: const Icon(
                          FIcons.trash2,
                          size: 15,
                          color: Color(0xFFDC2626),
                        ),
                        label: Text(
                          'Hapus Gambar',
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFFDC2626),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: unitNameController,
                      style: GoogleFonts.plusJakartaSans(fontSize: 14.5),
                      decoration: _softInputDecoration(
                        labelText: 'Nama Satuan (contoh: Box, Karton, Lusin)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: unitBarcodeController,
                            style: GoogleFonts.plusJakartaSans(fontSize: 14.5),
                            decoration: _softInputDecoration(
                              labelText: 'Barcode (opsional)',
                              hintText: 'Scan atau ketik',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: const Color(0xFF09090B),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: scanUnitBarcode,
                            child: const Padding(
                              padding: EdgeInsets.all(14),
                              child: Icon(
                                FIcons.scanBarcode,
                                color: Color(0xFFF2D06B),
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [CurrencyInputFormatter()],
                      style: GoogleFonts.plusJakartaSans(fontSize: 14.5),
                      decoration: _softInputDecoration(
                        labelText: 'Harga per Satuan',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: unitStockController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                      ],
                      style: GoogleFonts.plusJakartaSans(fontSize: 14.5),
                      decoration: _softInputDecoration(
                        labelText: 'Stok Awal (opsional)',
                        hintText: 'Contoh: 10 atau 10,5',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: unitMinStockController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                      ],
                      style: GoogleFonts.plusJakartaSans(fontSize: 14.5),
                      decoration: _softInputDecoration(
                        labelText: 'Stok Minimum',
                        hintText: 'Contoh: 5 atau 5,5',
                      ),
                    ),
                  ],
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
                        onPress: () {
                          if (unitNameController.text.isNotEmpty &&
                              priceController.text.isNotEmpty) {
                            setState(() {
                              final unitData = {
                                'unit_name': unitNameController.text.trim(),
                                'barcode':
                                    unitBarcodeController.text.trim().isEmpty
                                        ? null
                                        : unitBarcodeController.text.trim(),
                                'price': int.parse(
                                  priceController.text.replaceAll('.', ''),
                                ),
                                'stock': unitStockController.text.isEmpty
                                    ? 0.0
                                    : double.parse(
                                        unitStockController.text
                                            .replaceAll(',', '.'),
                                      ),
                                'min_stock': unitMinStockController.text.isEmpty
                                    ? 0.0
                                    : double.parse(
                                        unitMinStockController.text
                                            .replaceAll(',', '.'),
                                      ),
                                'image_path': unitImagePath,
                              };

                              if (isEditUnit) {
                                alternativeUnits[index] = unitData;
                              } else {
                                alternativeUnits.add(unitData);
                              }
                            });
                            Navigator.pop(dialogContext);
                          }
                        },
                        child: Text(isEditUnit ? 'Update' : 'Tambah'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);

    try {
      final db = await dbHelper.database;

      final existingProducts = await db.query(
        'products',
        where: 'barcode = ?',
        whereArgs: [barcodeController.text.trim()],
      );

      if (existingProducts.isNotEmpty) {
        if (!isEdit || existingProducts.first['id'] != widget.product!['id']) {
          if (mounted) {
            showWarungToast(
              context,
              title: 'Barcode sudah digunakan',
              description:
                  'Barcode "${barcodeController.text.trim()}" dipakai produk "${existingProducts.first['name']}".',
              type: WarungToastType.error,
              duration: const Duration(seconds: 4),
            );
          }
          setState(() => isSaving = false);
          return;
        }
      }

      for (var unit in alternativeUnits) {
        if (unit['barcode'] != null && unit['barcode'].toString().isNotEmpty) {
          final existingUnits = await db.query(
            'product_units',
            where: 'barcode = ?',
            whereArgs: [unit['barcode']],
          );

          if (existingUnits.isNotEmpty) {
            if (mounted) {
              showWarungToast(
                context,
                title: 'Barcode satuan digunakan',
                description:
                    'Barcode satuan "${unit['barcode']}" sudah terdaftar.',
                type: WarungToastType.error,
                duration: const Duration(seconds: 4),
              );
            }
            setState(() => isSaving = false);
            return;
          }
        }
      }

      double stock = stockController.text.isEmpty
          ? 0.0
          : double.parse(stockController.text.replaceAll(',', '.'));
      double minStock = minStockController.text.isEmpty
          ? 0.0
          : double.parse(minStockController.text.replaceAll(',', '.'));

      final productData = {
        'name': nameController.text.trim(),
        'barcode': barcodeController.text.trim(),
        'base_price': int.parse(basePriceController.text.replaceAll('.', '')),
        'base_unit': baseUnitController.text.trim(),
        'stock': stock,
        'min_stock': minStock,
        'image_path': imagePath,
      };

      int productId;
      if (isEdit) {
        productId = widget.product!['id'];
        await db.update(
          'products',
          productData,
          where: 'id = ?',
          whereArgs: [productId],
        );

        await db.delete(
          'product_units',
          where: 'product_id = ?',
          whereArgs: [productId],
        );
      } else {
        productId = await db.insert('products', productData);
      }

      for (var unit in alternativeUnits) {
        await dbHelper.addProductUnit(
          productId,
          unit['unit_name'],
          unit['price'],
          barcode: unit['barcode'],
          stock: unit['stock'],
          minStock: unit['min_stock'],
          imagePath: unit['image_path'],
        );
      }

      if (mounted) {
        showWarungToast(
          context,
          title: isEdit ? 'Produk diperbarui!' : 'Produk ditambahkan!',
          description: nameController.text.trim(),
          type: WarungToastType.success,
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = '$e';

        if (e.toString().contains(
          'UNIQUE constraint failed: products.barcode',
        )) {
          errorMessage = 'Barcode produk sudah digunakan. Gunakan barcode lain.';
        } else if (e.toString().contains(
          'UNIQUE constraint failed: product_units.barcode',
        )) {
          errorMessage =
              'Barcode satuan alternatif sudah digunakan. Gunakan barcode lain.';
        }

        showWarungToast(
          context,
          title: 'Gagal menyimpan produk',
          description: errorMessage,
          type: WarungToastType.error,
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Widget _buildSectionCard({
    required String title,
    String? subtitle,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(FIcons.arrowLeft, color: Color(0xFF18181B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEdit ? 'Edit Produk' : 'Tambah Produk',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF18181B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Informasi Produk
              _buildSectionCard(
                title: 'Informasi Produk',
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: barcodeController,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF09090B),
                          ),
                          decoration: _softInputDecoration(
                            labelText: 'Barcode',
                            hintText: 'Scan atau ketik barcode',
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Barcode tidak boleh kosong';
                            }
                            return null;
                          },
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
                            padding: EdgeInsets.all(16),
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
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: nameController,
                    style: GoogleFonts.plusJakartaSans(fontSize: 15),
                    decoration: _softInputDecoration(
                      labelText: 'Nama Produk',
                      hintText: 'Masukkan nama produk',
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Nama produk tidak boleh kosong';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Gambar Produk
              _buildSectionCard(
                title: 'Gambar Produk',
                subtitle: 'Opsional, membantu identifikasi saat transaksi',
                children: [
                  Center(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            width: 130,
                            height: 130,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: imagePath != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.file(
                                      File(imagePath!),
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        FIcons.imagePlus,
                                        size: 36,
                                        color: Color(0xFF9CA3AF),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Tap pilih gambar',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          color: const Color(0xFF4B5563),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FButton(
                                style: FButtonStyle.outline(),
                                prefix: const Icon(FIcons.image, size: 17),
                                onPress: _pickImage,
                                child: Text(
                                  imagePath != null
                                      ? 'Ganti Gambar'
                                      : 'Pilih Gambar',
                                ),
                              ),
                            ),
                            if (imagePath != null) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: FButton(
                                  style: FButtonStyle.destructive(),
                                  prefix: const Icon(FIcons.trash2, size: 17),
                                  onPress: () {
                                    setState(() {
                                      imagePath = null;
                                    });
                                  },
                                  child: const Text('Hapus'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Satuan Dasar & Harga
              _buildSectionCard(
                title: 'Satuan Dasar & Harga',
                children: [
                  TextFormField(
                    controller: baseUnitController,
                    style: GoogleFonts.plusJakartaSans(fontSize: 15),
                    decoration: _softInputDecoration(
                      labelText: 'Satuan (contoh: pcs, kg, liter)',
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Satuan tidak boleh kosong';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: basePriceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CurrencyInputFormatter()],
                    style: GoogleFonts.plusJakartaSans(fontSize: 15),
                    decoration: _softInputDecoration(
                      labelText: 'Harga per Satuan Dasar',
                      prefixText: 'Rp ',
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Harga tidak boleh kosong';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Stok Satuan Dasar
              _buildSectionCard(
                title: 'Stok Satuan Dasar',
                subtitle: 'Gunakan koma untuk angka desimal (contoh: 10,5)',
                children: [
                  TextFormField(
                    controller: stockController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                    ],
                    style: GoogleFonts.plusJakartaSans(fontSize: 15),
                    decoration: _softInputDecoration(
                      labelText: 'Stok Awal (opsional)',
                      hintText: 'Contoh: 100 atau 100,5',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: minStockController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                    ],
                    style: GoogleFonts.plusJakartaSans(fontSize: 15),
                    decoration: _softInputDecoration(
                      labelText: 'Stok Minimum (notifikasi stok menipis)',
                      hintText: 'Contoh: 10 atau 10,5',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Satuan Alternatif
              _buildSectionCard(
                title: 'Satuan Alternatif',
                subtitle: 'Opsional (misal: Box, Karton, Lusin)',
                trailing: FButton(
                  style: FButtonStyle.outline(),
                  prefix: const Icon(FIcons.plus, size: 16),
                  onPress: _addAlternativeUnit,
                  child: const Text('Tambah'),
                ),
                children: [
                  if (alternativeUnits.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F8FA),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          'Belum ada satuan alternatif',
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF4B5563),
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    )
                  else
                    ...alternativeUnits.asMap().entries.map((entry) {
                      final index = entry.key;
                      final unit = entry.value;
                      final unitImagePath = unit['image_path'];
                      final unitBarcode = unit['barcode'];
                      final unitStock = unit['stock'] ?? 0.0;
                      final unitMinStock = unit['min_stock'] ?? 0.0;
                      final isLowStock =
                          unitStock <= unitMinStock && unitMinStock > 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isLowStock
                              ? const Color(0xFFFFFBEB)
                              : const Color(0xFFF8F8FA),
                          borderRadius: BorderRadius.circular(14),
                        ),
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
                                          color: Color(0xFF9CA3AF),
                                          size: 20,
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      FIcons.package,
                                      color: Color(0xFF18181B),
                                      size: 20,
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
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: const Color(0xFF09090B),
                                    ),
                                  ),
                                  if (unitBarcode != null &&
                                      unitBarcode.toString().isNotEmpty)
                                    Text(
                                      'Barcode: $unitBarcode',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: const Color(0xFF4B5563),
                                      ),
                                    ),
                                  Text(
                                    '${NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(unit['price'])} • Stok: ${_formatNumber(unitStock)}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      color: isLowStock
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF4B5563),
                                      fontWeight: isLowStock
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                FIcons.pencil,
                                color: Color(0xFF18181B),
                                size: 18,
                              ),
                              onPressed: () => _editAlternativeUnit(index),
                            ),
                            IconButton(
                              icon: const Icon(
                                FIcons.trash2,
                                color: Color(0xFFDC2626),
                                size: 18,
                              ),
                              onPressed: () {
                                setState(() {
                                  alternativeUnits.removeAt(index);
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
              const SizedBox(height: 22),

              // Tombol Simpan
              FButton(
                onPress: isSaving ? null : _saveProduct,
                prefix: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        FIcons.check,
                        size: 20,
                        color: Color(0xFFF2D06B),
                      ),
                child: Text(
                  isSaving
                      ? 'Menyimpan...'
                      : (isEdit ? 'Update Produk' : 'Simpan Produk'),
                ),
              ),
            ],
          ),
        ),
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
        backgroundColor: const Color(0xFF18181B),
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
