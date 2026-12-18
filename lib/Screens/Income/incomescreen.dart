import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:warung_kita/Screens/Cashier/cashierscreen.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/services/printer_service.dart';
import 'package:warung_kita/services/store_settings.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class IncomeScreen extends StatefulWidget {
  const IncomeScreen({super.key});

  @override
  State<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends State<IncomeScreen> {
  final dbHelper = DatabaseHelper.instance;
  final printerService = PrinterService();
  final formatCurrency = NumberFormat.currency(
    locale: 'id',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  DateTimeRange? selectedDateRange;
  int totalIncome = 0;
  List<Map<String, dynamic>> transactions = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadIncomeData();
  }

  Future<void> _loadIncomeData() async {
    final db = await dbHelper.database;

    String whereClause = "";
    List<dynamic> whereArgs = [];

    if (selectedDateRange != null) {
      String startDate = DateFormat(
        'yyyy-MM-dd',
      ).format(selectedDateRange!.start);
      String endDate = DateFormat('yyyy-MM-dd').format(selectedDateRange!.end);
      whereClause = "WHERE DATE(t.created_at) BETWEEN ? AND ?";
      whereArgs = [startDate, endDate];
    } else {
      String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      whereClause = "WHERE DATE(t.created_at) = ?";
      whereArgs = [today];
    }

    final totalResult = await db.rawQuery('''
      SELECT SUM(total_amount) as total FROM transactions t $whereClause
    ''', whereArgs);

    final listResult = await db.rawQuery('''
      SELECT * FROM transactions t $whereClause ORDER BY t.created_at DESC
    ''', whereArgs);

    if (!mounted) return;
    setState(() {
      totalIncome = (totalResult.first['total'] ?? 0) as int;
      transactions = listResult;
      isLoading = false;
    });
  }

  Future<List<Map<String, dynamic>>> _getTransactionItems(
    int transactionId,
  ) async {
    final db = await dbHelper.database;

    final result = await db.rawQuery(
      '''
      SELECT ti.*, p.name, p.base_unit, p.stock
      FROM transaction_items ti
      JOIN products p ON ti.product_id = p.id
      WHERE ti.transaction_id = ?
    ''',
      [transactionId],
    );

    return result;
  }

  Future<int> _getDailyTransactionNumber(Map<String, dynamic> trx) async {
    final db = await dbHelper.database;

    String transactionDate = DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime.parse(trx['created_at']));

    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as count FROM transactions
      WHERE DATE(created_at) = ? AND id <= ?
      ORDER BY created_at ASC
    ''',
      [transactionDate, trx['id']],
    );

    return (result.first['count'] ?? 0) as int;
  }

  Future<void> _pickDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      initialDateRange:
          selectedDateRange ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 7)),
            end: DateTime.now(),
          ),
    );

    if (picked != null) {
      setState(() {
        selectedDateRange = picked;
      });
      _loadIncomeData();
    }
  }

  Future<void> _reprintReceipt(Map<String, dynamic> trx) async {
    if (!printerService.connected || printerService.selectedDevice == null) {
      if (mounted) {
        showWarungToast(
          context,
          title: 'Printer belum terhubung',
          description: 'Hubungkan printer di halaman utama terlebih dahulu.',
          type: WarungToastType.warning,
        );
      }
      return;
    }

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final items = await _getTransactionItems(trx['id']);
      final dailyNumber = await _getDailyTransactionNumber(trx);
      final store = StoreSettings.instance;

      printerService.printer.printNewLine();
      printerService.printer.printCustom(store.storeName, 3, 1);
      if (store.storeAddress.isNotEmpty) {
        printerService.printer.printCustom(store.storeAddress, 1, 1);
      }
      if (store.storePhone.isNotEmpty) {
        printerService.printer.printCustom("Telp: ${store.storePhone}", 1, 1);
      }
      printerService.printer.printCustom("Transaksi #$dailyNumber", 1, 1);
      printerService.printer.printCustom(
        DateFormat(
          'dd MMM yyyy, HH:mm',
        ).format(DateTime.parse(trx['created_at'])),
        1,
        1,
      );
      printerService.printer.printNewLine();

      for (var item in items) {
        final name = item['name'];
        final qty = item['quantity'];
        final price = item['price'];
        final unit = item['unit_name'] ?? 'pcs';
        final subtotal = (qty * price).round();

        final qtyStr = (qty is double ? qty : (qty as num).toDouble())
            .toStringAsFixed((qty % 1 == 0) ? 0 : 1);

        printerService.printer.printLeftRight(
          name,
          formatCurrency.format(subtotal),
          1,
        );
        printerService.printer.printCustom(
          "$qtyStr $unit x ${formatCurrency.format(price)}",
          0,
          0,
        );
      }

      printerService.printer.printNewLine();
      printerService.printer.printLeftRight(
        "TOTAL",
        formatCurrency.format(trx['total_amount']),
        2,
      );

      final paymentMethod = trx['payment_method'] ?? 'cash';
      final cashReceived = trx['cash_received'] ?? 0;
      final changeAmount = trx['change_amount'] ?? 0;

      printerService.printer.printLeftRight(
        "METODE",
        paymentMethod == 'cash' ? 'TUNAI' : 'QRIS',
        1,
      );

      if (paymentMethod == 'cash' && cashReceived > 0) {
        printerService.printer.printLeftRight(
          "TUNAI",
          formatCurrency.format(cashReceived),
          1,
        );
        printerService.printer.printLeftRight(
          "KEMBALI",
          formatCurrency.format(changeAmount),
          1,
        );
      }

      printerService.printer.printNewLine();
      printerService.printer.printCustom(
        store.receiptFooter,
        1,
        1,
      );
      printerService.printer.printCustom("--- CETAK ULANG ---", 0, 1);
      printerService.printer.printNewLine();
      printerService.printer.printNewLine();

      if (mounted) {
        Navigator.pop(context);
        showWarungToast(
          context,
          title: 'Struk berhasil dicetak',
          description: 'Transaksi #$dailyNumber',
          type: WarungToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        showWarungToast(
          context,
          title: 'Gagal mencetak struk',
          description: '$e',
          type: WarungToastType.error,
        );
      }
    }
  }

  Future<void> _editTransaction(Map<String, dynamic> trx) async {
    final items = await _getTransactionItems(trx['id']);

    if (mounted) {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CashierScreen(
            editMode: true,
            transactionId: trx['id'],
            existingCart: items,
          ),
        ),
      );

      if (result == true) {
        _loadIncomeData();
      }
    }
  }

  void _showTransactionActions(Map<String, dynamic> trx) async {
    final dailyNumber = await _getDailyTransactionNumber(trx);
    if (!mounted) return;

    final isCash = (trx['payment_method'] ?? 'cash') == 'cash';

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
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Transaksi #$dailyNumber',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF09090B),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat(
                  'dd MMM yyyy, HH:mm',
                ).format(DateTime.parse(trx['created_at'])),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: const Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isCash
                      ? const Color(0xFFFAF6EB)
                      : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCash ? FIcons.banknote : FIcons.qrCode,
                      size: 15,
                      color: isCash
                          ? const Color(0xFFB7841E)
                          : const Color(0xFF09090B),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isCash ? 'Cash' : 'QRIS',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isCash
                            ? const Color(0xFFB7841E)
                            : const Color(0xFF09090B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _buildActionTile(
                icon: FIcons.info,
                title: 'Lihat Detail',
                subtitle: 'Lihat daftar produk yang dibeli',
                accentColor: const Color(0xFF09090B),
                bgColor: const Color(0xFFF3F4F6),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showTransactionDetail(trx);
                },
              ),
              const SizedBox(height: 8),
              _buildActionTile(
                icon: FIcons.pencil,
                title: 'Edit Transaksi',
                subtitle: 'Ubah produk di halaman kasir',
                accentColor: const Color(0xFFB7841E),
                bgColor: const Color(0xFFFAF6EB),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _editTransaction(trx);
                },
              ),
              const SizedBox(height: 8),
              _buildActionTile(
                icon: FIcons.printer,
                title: 'Cetak Ulang Struk',
                subtitle: printerService.connected
                    ? 'Printer siap digunakan'
                    : 'Printer belum terhubung',
                accentColor: printerService.connected
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFDC2626),
                bgColor: printerService.connected
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFFEF2F2),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _reprintReceipt(trx);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accentColor,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF6F7F9),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                FIcons.chevronRight,
                size: 16,
                color: Color(0xFF9CA3AF),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTransactionDetail(Map<String, dynamic> trx) async {
    final items = await _getTransactionItems(trx['id']);
    final dailyNumber = await _getDailyTransactionNumber(trx);

    if (!mounted) return;
    final isCash = (trx['payment_method'] ?? 'cash') == 'cash';

    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF09090B),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF27272A),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          FIcons.receipt,
                          color: Color(0xFFF2D06B),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Detail Transaksi',
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '#$dailyNumber',
                              style: GoogleFonts.plusJakartaSans(
                                color: const Color(0xFFF2D06B),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF27272A),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${items.length} item',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Info Tanggal & Metode
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F7F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        FIcons.clock,
                        size: 15,
                        color: Color(0xFF4B5563),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat(
                          'dd MMM yyyy, HH:mm',
                        ).format(DateTime.parse(trx['created_at'])),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isCash
                              ? const Color(0xFFFAF6EB)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isCash ? 'Cash' : 'QRIS',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isCash
                                ? const Color(0xFFB7841E)
                                : const Color(0xFF09090B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                items.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Tidak ada detail belanja',
                          style: GoogleFonts.plusJakartaSans(
                            color: const Color(0xFF4B5563),
                          ),
                        ),
                      )
                    : ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.36,
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(
                            color: Color(0xFFF3F4F6),
                            height: 1,
                          ),
                          itemBuilder: (_, idx) {
                            final item = items[idx];
                            final qty = item['quantity'] is int
                                ? (item['quantity'] as int).toDouble()
                                : item['quantity'] as double;
                            final price = (item['price'] as int).toDouble();
                            final subtotal = (price * qty).round();
                            final qtyText = qty % 1 == 0
                                ? qty.toInt().toString()
                                : qty.toString().replaceAll('.', ',');

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF3F4F6),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${idx + 1}',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: const Color(0xFF09090B),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['name'],
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF09090B),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '$qtyText ${item['unit_name']} × ${formatCurrency.format(price)}',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            color: const Color(0xFF4B5563),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    formatCurrency.format(subtotal),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFFB7841E),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                const SizedBox(height: 14),

                // Total
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF6EB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Belanja',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF09090B),
                        ),
                      ),
                      Text(
                        formatCurrency.format(trx['total_amount']),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFB7841E),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: FButton(
                        style: FButtonStyle.outline(),
                        prefix: const Icon(FIcons.pencil, size: 16),
                        onPress: () {
                          Navigator.pop(dialogContext);
                          _editTransaction(trx);
                        },
                        child: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FButton(
                        onPress: () => Navigator.pop(dialogContext),
                        child: const Text('Tutup'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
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
          icon: const Icon(FIcons.arrowLeft, color: Color(0xFF09090B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Pemasukan',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(
              FIcons.printer,
              color: printerService.connected
                  ? const Color(0xFF16A34A)
                  : const Color(0xFF9CA3AF),
              size: 20,
            ),
          ),
          IconButton(
            icon: const Icon(FIcons.calendarRange, color: Color(0xFF09090B)),
            tooltip: 'Pilih Range Tanggal',
            onPressed: _pickDateRange,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadIncomeData,
              color: const Color(0xFFD9A638),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!printerService.connected) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF6EB),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                FIcons.printer,
                                color: Color(0xFFB7841E),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Printer Belum Terhubung',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF09090B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Hubungkan di halaman utama untuk cetak struk.',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: const Color(0xFF4B5563),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Hero Card Total Pemasukan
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Pemasukan',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              color: const Color(0xFFA1A1AA),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatCurrency.format(totalIncome),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFF2D06B),
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            selectedDateRange != null
                                ? '${DateFormat('dd MMM yyyy').format(selectedDateRange!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange!.end)}'
                                : 'Hari ini',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              color: const Color(0xFFD4D4D8),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    Text(
                      'Riwayat Transaksi',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    const SizedBox(height: 12),

                    transactions.isEmpty
                        ? Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(36),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  FIcons.receipt,
                                  size: 44,
                                  color: Color(0xFF9CA3AF),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Tidak ada transaksi',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF4B5563),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: transactions.length,
                            itemBuilder: (context, index) {
                              final trx = transactions[index];
                              return FutureBuilder<int>(
                                future: _getDailyTransactionNumber(trx),
                                builder: (context, snapshot) {
                                  final dailyNumber =
                                      snapshot.data ?? trx['id'];
                                  final paymentMethod =
                                      trx['payment_method'] ?? 'cash';
                                  final isCash = paymentMethod == 'cash';

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.03),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      borderRadius: BorderRadius.circular(16),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () =>
                                            _showTransactionActions(trx),
                                        child: Padding(
                                          padding: const EdgeInsets.all(14),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(11),
                                                decoration: BoxDecoration(
                                                  color: isCash
                                                      ? const Color(0xFFFAF6EB)
                                                      : const Color(0xFFF3F4F6),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: Icon(
                                                  isCash
                                                      ? FIcons.banknote
                                                      : FIcons.qrCode,
                                                  color: isCash
                                                      ? const Color(0xFFB7841E)
                                                      : const Color(0xFF09090B),
                                                  size: 20,
                                                ),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Transaksi #$dailyNumber',
                                                      style: GoogleFonts
                                                          .plusJakartaSans(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: const Color(
                                                            0xFF09090B),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      DateFormat(
                                                        'dd MMM yyyy, HH:mm',
                                                      ).format(
                                                        DateTime.parse(
                                                          trx['created_at'],
                                                        ),
                                                      ),
                                                      style: GoogleFonts
                                                          .plusJakartaSans(
                                                        fontSize: 12.5,
                                                        color: const Color(
                                                            0xFF4B5563),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isCash
                                                            ? const Color(
                                                                0xFFFAF6EB)
                                                            : const Color(
                                                                0xFFF3F4F6),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: Text(
                                                        isCash
                                                            ? 'Cash'
                                                            : 'QRIS',
                                                        style: GoogleFonts
                                                            .plusJakartaSans(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: isCash
                                                              ? const Color(
                                                                  0xFFB7841E)
                                                              : const Color(
                                                                  0xFF09090B),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                formatCurrency.format(
                                                  trx['total_amount'],
                                                ),
                                                style: GoogleFonts
                                                    .plusJakartaSans(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      const Color(0xFF09090B),
                                                ),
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
                  ],
                ),
              ),
            ),
    );
  }
}
