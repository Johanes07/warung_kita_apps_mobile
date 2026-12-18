import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/services/printer_service.dart';
import 'package:warung_kita/services/store_settings.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class CheckoutScreen extends StatefulWidget {
  final List<Map<String, dynamic>> cart;
  final int totalAmount;
  final bool editMode;
  final int? transactionId;
  final int? dailyNumber;

  const CheckoutScreen({
    super.key,
    required this.cart,
    required this.totalAmount,
    this.editMode = false,
    this.transactionId,
    this.dailyNumber,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final dbHelper = DatabaseHelper.instance;
  final printerService = PrinterService();
  final TextEditingController cashController = TextEditingController();
  final formatCurrency = NumberFormat.currency(
    locale: 'id',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  String paymentMethod = 'cash'; // 'cash' atau 'qris'
  int cashReceived = 0;
  int changeAmount = 0;
  bool isProcessing = false;

  @override
  void dispose() {
    cashController.dispose();
    super.dispose();
  }

  void _updateCash(int amount) {
    setState(() {
      cashReceived = amount;
      cashController.text = formatCurrency.format(amount).replaceAll('Rp ', '');
      _calculateChange();
    });
  }

  void _calculateChange() {
    setState(() {
      changeAmount = cashReceived - widget.totalAmount;
    });
  }

  void _onCashInputChanged(String value) {
    final cleanValue = value.replaceAll('.', '').replaceAll(',', '');
    if (cleanValue.isEmpty) {
      setState(() {
        cashReceived = 0;
        changeAmount = 0;
      });
      return;
    }

    setState(() {
      cashReceived = int.tryParse(cleanValue) ?? 0;
      _calculateChange();
    });
  }

  Future<void> _processCheckout() async {
    if (paymentMethod == 'cash' && cashReceived < widget.totalAmount) {
      showWarungFeedbackSheet(
        context,
        title: 'Pembayaran kurang',
        description: 'Uang yang diterima kurang dari total belanja.',
        type: WarungToastType.error,
      );
      return;
    }

    setState(() => isProcessing = true);

    try {
      final db = await dbHelper.database;
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('user_id') ?? 1;
      int transactionId;
      int dailyNumber;

      if (widget.editMode && widget.transactionId != null) {
        transactionId = widget.transactionId!;
        await db.update(
          'transactions',
          {
            'total_amount': widget.totalAmount,
            'payment_method': paymentMethod,
            'cash_received': paymentMethod == 'cash' ? cashReceived : 0,
            'change_amount': paymentMethod == 'cash' ? changeAmount : 0,
          },
          where: 'id = ?',
          whereArgs: [widget.transactionId],
        );

        await db.delete(
          'transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [widget.transactionId],
        );

        for (var item in widget.cart) {
          await db.insert('transaction_items', {
            'transaction_id': widget.transactionId,
            'product_id': item['id'],
            'quantity': item['qty'],
            'unit_name': item['unit'],
            'price': item['price'],
          });

          final product = await db.query(
            'products',
            where: 'id = ?',
            whereArgs: [item['id']],
          );

          if (product.isNotEmpty) {
            final baseUnit = product.first['base_unit'];

            if (item['unit'] == baseUnit) {
              await db.rawUpdate(
                'UPDATE products SET stock = stock - ? WHERE id = ?',
                [item['qty'], item['id']],
              );
            } else {
              await db.rawUpdate(
                '''UPDATE product_units 
                   SET stock = stock - ? 
                   WHERE product_id = ? AND unit_name = ?''',
                [item['qty'], item['id'], item['unit']],
              );
            }
          }
        }

        dailyNumber = widget.dailyNumber ?? transactionId;
      } else {
        transactionId = await db.insert('transactions', {
          'user_id': userId,
          'total_amount': widget.totalAmount,
          'payment_method': paymentMethod,
          'cash_received': paymentMethod == 'cash' ? cashReceived : 0,
          'change_amount': paymentMethod == 'cash' ? changeAmount : 0,
          'created_at': DateTime.now().toIso8601String(),
        });

        for (var item in widget.cart) {
          await db.insert('transaction_items', {
            'transaction_id': transactionId,
            'product_id': item['id'],
            'quantity': item['qty'],
            'unit_name': item['unit'],
            'price': item['price'],
          });

          final product = await db.query(
            'products',
            where: 'id = ?',
            whereArgs: [item['id']],
          );

          if (product.isNotEmpty) {
            final baseUnit = product.first['base_unit'];

            if (item['unit'] == baseUnit) {
              await db.rawUpdate(
                'UPDATE products SET stock = stock - ? WHERE id = ?',
                [item['qty'], item['id']],
              );
            } else {
              await db.rawUpdate(
                '''UPDATE product_units 
                   SET stock = stock - ? 
                   WHERE product_id = ? AND unit_name = ?''',
                [item['qty'], item['id'], item['unit']],
              );
            }
          }
        }

        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        final result = await db.rawQuery(
          '''
          SELECT COUNT(*) as count FROM transactions
          WHERE DATE(created_at) = ? AND id <= ?
          ORDER BY created_at ASC
        ''',
          [today, transactionId],
        );
        dailyNumber = result.first['count'] as int;
      }

      setState(() => isProcessing = false);

      if (mounted) {
        await _showReceiptPreview(transactionId, dailyNumber);
      }
    } catch (e) {
      setState(() => isProcessing = false);
      if (mounted) {
        showWarungFeedbackSheet(
          context,
          title: 'Terjadi kesalahan',
          description: '$e',
          type: WarungToastType.error,
        );
      }
    }
  }

  Future<void> _showReceiptPreview(int transactionId, int dailyNumber) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ReceiptPreviewDialog(
        transactionId: transactionId,
        dailyNumber: dailyNumber,
        cart: widget.cart,
        totalAmount: widget.totalAmount,
        paymentMethod: paymentMethod,
        cashReceived: cashReceived,
        changeAmount: changeAmount,
        printerService: printerService,
        formatCurrency: formatCurrency,
        editMode: widget.editMode,
      ),
    );

    if (mounted && result == true) {
      Navigator.pop(context, true);
    }
  }

  Widget _buildPaymentMethodButton({
    required String method,
    required String label,
    required IconData icon,
  }) {
    final isSelected = paymentMethod == method;

    return Material(
      color: isSelected ? const Color(0xFF09090B) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          setState(() {
            paymentMethod = method;
            if (method == 'qris') {
              cashReceived = 0;
              changeAmount = 0;
              cashController.clear();
            }
          });
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: isSelected
                ? Border.all(color: const Color(0xFFD9A638), width: 1.5)
                : null,
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? const Color(0xFFF2D06B)
                    : const Color(0xFF09090B),
                size: 28,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : const Color(0xFF09090B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickCashButton(int amount) {
    final isSelected = cashReceived == amount;

    return Expanded(
      child: Material(
        color: isSelected ? const Color(0xFF09090B) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => _updateCash(amount),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: isSelected
                  ? Border.all(color: const Color(0xFFD9A638), width: 1.5)
                  : null,
            ),
            child: Column(
              children: [
                Icon(
                  FIcons.banknote,
                  color: isSelected
                      ? const Color(0xFFF2D06B)
                      : const Color(0xFF4B5563),
                  size: 20,
                ),
                const SizedBox(height: 5),
                Text(
                  formatCurrency.format(amount),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : const Color(0xFF09090B),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          'Checkout',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            // Total Belanja Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF09090B),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    'Total Belanja',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFFA1A1AA),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatCurrency.format(widget.totalAmount),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFF2D06B),
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Metode Pembayaran
            Text(
              'Metode Pembayaran',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF09090B),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildPaymentMethodButton(
                    method: 'cash',
                    label: 'Cash',
                    icon: FIcons.banknote,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildPaymentMethodButton(
                    method: 'qris',
                    label: 'QRIS',
                    icon: FIcons.qrCode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Cash Payment Section
            if (paymentMethod == 'cash') ...[
              Text(
                'Nominal Cepat',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF09090B),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildQuickCashButton(20000),
                  const SizedBox(width: 8),
                  _buildQuickCashButton(50000),
                  const SizedBox(width: 8),
                  _buildQuickCashButton(100000),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Uang Diterima',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF09090B),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cashController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  TextInputFormatter.withFunction((oldValue, newValue) {
                    if (newValue.text.isEmpty) {
                      return newValue;
                    }
                    final number = int.parse(newValue.text);
                    final formatted = formatCurrency
                        .format(number)
                        .replaceAll('Rp ', '');
                    return TextEditingValue(
                      text: formatted,
                      selection: TextSelection.collapsed(
                        offset: formatted.length,
                      ),
                    );
                  }),
                ],
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  prefixStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF09090B),
                  ),
                  hintText: '0',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF6B7280),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xFFD9A638),
                      width: 1.8,
                    ),
                  ),
                ),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF09090B),
                ),
                onChanged: _onCashInputChanged,
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: changeAmount >= 0
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Kembalian',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    Text(
                      formatCurrency.format(changeAmount),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: changeAmount >= 0
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 28),

            // Checkout Button
            FButton(
              onPress: isProcessing ? null : _processCheckout,
              prefix: isProcessing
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
                isProcessing
                    ? 'Memproses...'
                    : (widget.editMode
                        ? 'Update Pembelian'
                        : 'Selesaikan Pembayaran'),
              ),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }
}

// Receipt Preview Dialog
class _ReceiptPreviewDialog extends StatefulWidget {
  final int transactionId;
  final int dailyNumber;
  final List<Map<String, dynamic>> cart;
  final int totalAmount;
  final String paymentMethod;
  final int cashReceived;
  final int changeAmount;
  final PrinterService printerService;
  final NumberFormat formatCurrency;
  final bool editMode;

  const _ReceiptPreviewDialog({
    required this.transactionId,
    required this.dailyNumber,
    required this.cart,
    required this.totalAmount,
    required this.paymentMethod,
    required this.cashReceived,
    required this.changeAmount,
    required this.printerService,
    required this.formatCurrency,
    required this.editMode,
  });

  @override
  State<_ReceiptPreviewDialog> createState() => _ReceiptPreviewDialogState();
}

class _ReceiptPreviewDialogState extends State<_ReceiptPreviewDialog> {
  bool isPrinting = false;

  Future<void> _printReceipt() async {
    if (!widget.printerService.connected) {
      showWarungFeedbackSheet(
        context,
        title: 'Printer belum terhubung',
        description: 'Hubungkan printer di menu Home terlebih dahulu.',
        type: WarungToastType.warning,
      );
      return;
    }

    setState(() => isPrinting = true);

    try {
      await widget.printerService.printReceipt(
        transactionId: widget.transactionId,
        dailyNumber: widget.dailyNumber,
        cart: widget.cart,
        totalAmount: widget.totalAmount,
        paymentMethod: widget.paymentMethod,
        cashReceived: widget.cashReceived,
        changeAmount: widget.changeAmount,
      );

      if (mounted) {
        showWarungFeedbackSheet(
          context,
          title: 'Struk berhasil dicetak!',
          description: 'Transaksi selesai dan struk sudah dikirim ke printer.',
          type: WarungToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showWarungFeedbackSheet(
          context,
          title: 'Gagal mencetak',
          description: '$e',
          type: WarungToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => isPrinting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
          maxWidth: 400,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header Sukses (Hijau)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: const BoxDecoration(
                color: Color(0xFF16A34A),
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Column(
                children: [
                  const Icon(
                    FIcons.circleCheck,
                    color: Colors.white,
                    size: 54,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.editMode
                        ? 'Pembelian Diupdate!'
                        : 'Pembayaran Berhasil!',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Transaksi #${widget.dailyNumber}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      color: Colors.white.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            // Receipt Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          Text(
                            StoreSettings.instance.storeName,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF09090B),
                            ),
                          ),
                          if (StoreSettings.instance.storeAddress.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              StoreSettings.instance.storeAddress,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                          if (StoreSettings.instance.storePhone.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Telp: ${StoreSettings.instance.storePhone}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            DateFormat(
                              'dd MMM yyyy, HH:mm',
                            ).format(DateTime.now()),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              color: const Color(0xFF4B5563),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Color(0xFFE5E7EB)),
                    const SizedBox(height: 12),

                    // Items
                    ...widget.cart.map((item) {
                      final qty = item['qty'] is int
                          ? (item['qty'] as int).toDouble()
                          : item['qty'] as double;
                      final price = (item['price'] as int).toDouble();
                      final subtotal = (price * qty).round();
                      final qtyText = qty % 1 == 0
                          ? qty.toInt().toString()
                          : qty.toString().replaceAll('.', ',');

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item['name'],
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF09090B),
                                    ),
                                  ),
                                ),
                                Text(
                                  widget.formatCurrency.format(subtotal),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF09090B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$qtyText ${item['unit']} × ${widget.formatCurrency.format(price)}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),

                    const Divider(color: Color(0xFFE5E7EB)),
                    const SizedBox(height: 12),

                    // Total
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'TOTAL',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF09090B),
                          ),
                        ),
                        Text(
                          widget.formatCurrency.format(widget.totalAmount),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFB7841E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Payment Details
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F7F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Metode',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  color: const Color(0xFF4B5563),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFAF6EB),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  widget.paymentMethod == 'cash'
                                      ? 'TUNAI'
                                      : 'QRIS',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFB7841E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (widget.paymentMethod == 'cash' &&
                              widget.cashReceived > 0) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Tunai',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: const Color(0xFF4B5563),
                                  ),
                                ),
                                Text(
                                  widget.formatCurrency.format(
                                    widget.cashReceived,
                                  ),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF09090B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Kembali',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: const Color(0xFF4B5563),
                                  ),
                                ),
                                Text(
                                  widget.formatCurrency.format(
                                    widget.changeAmount,
                                  ),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF16A34A),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Center(
                      child: Text(
                        StoreSettings.instance.receiptFooter,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Action Buttons
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: const BoxDecoration(
                color: Color(0xFFF6F7F9),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.printerService.connected)
                    FButton(
                      onPress: isPrinting ? null : _printReceipt,
                      prefix: isPrinting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              FIcons.printer,
                              size: 18,
                              color: Color(0xFFF2D06B),
                            ),
                      child: Text(isPrinting ? 'Mencetak...' : 'Cetak Struk'),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            FIcons.triangleAlert,
                            color: Color(0xFFD97706),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Printer belum terhubung',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  FButton(
                    style: FButtonStyle.outline(),
                    prefix: const Icon(
                      FIcons.check,
                      size: 18,
                      color: Color(0xFF16A34A),
                    ),
                    onPress: () => Navigator.pop(context, true),
                    child: Text(
                      'Selesai',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF16A34A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
