import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/services/store_settings.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final dbHelper = DatabaseHelper.instance;
  List<Map<String, dynamic>> transactions = [];
  bool isLoading = true;

  DateTimeRange? selectedRange;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  pw.Widget _tableHeader(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
      ),
    );
  }

  pw.Widget _tableCell(String text, {pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        textAlign: align,
        style: const pw.TextStyle(fontSize: 10),
      ),
    );
  }

  /// ✅ MENGHITUNG NOMOR TRANSAKSI PER HARI
  Future<int> _getDailyTransactionNumber(Map<String, dynamic> trx) async {
    final db = await dbHelper.database;

    String transactionDate = DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime.parse(trx['created_at'].toString()));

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

  /// ================= LOAD TRANSAKSI =================
  Future<void> _loadTransactions() async {
    final db = await dbHelper.database;

    String whereClause = '';
    List<dynamic> whereArgs = [];

    if (selectedRange != null) {
      String startDate = DateFormat('yyyy-MM-dd').format(selectedRange!.start);
      String endDate = DateFormat('yyyy-MM-dd').format(selectedRange!.end);

      whereClause = 'WHERE DATE(created_at) BETWEEN ? AND ?';
      whereArgs = [startDate, endDate];
    }

    final listResult = await db.rawQuery('''
      SELECT * FROM transactions 
      $whereClause 
      ORDER BY created_at ASC
    ''', whereArgs);

    if (!mounted) return;
    setState(() {
      transactions = listResult;
      isLoading = false;
    });
  }

  /// ✅ AMBIL DETAIL PRODUK DARI TRANSAKSI
  Future<List<Map<String, dynamic>>> _getTransactionItems(
    int transactionId,
  ) async {
    final db = await dbHelper.database;
    final result = await db.rawQuery(
      '''
      SELECT ti.*, p.name, p.base_unit
      FROM transaction_items ti
      JOIN products p ON ti.product_id = p.id
      WHERE ti.transaction_id = ?
    ''',
      [transactionId],
    );
    return result;
  }

  /// ================= RESET TRANSAKSI =================
  Future<void> _resetTransactions() async {
    final db = await dbHelper.database;
    await db.delete('transactions');
    await db.delete('transaction_items');

    if (!mounted) return;
    setState(() {
      transactions.clear();
    });

    showWarungToast(
      context,
      title: 'Riwayat direset',
      description: 'Semua data transaksi berhasil dihapus.',
      type: WarungToastType.success,
    );
  }

  void _confirmReset() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Konfirmasi Reset',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus semua data transaksi?',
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
                    Navigator.pop(dialogContext);
                    _resetTransactions();
                  },
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// ================= EXPORT PDF RINGKAS =================
  Future<void> _exportPDF() async {
    if (transactions.isEmpty) {
      showWarungToast(
        context,
        title: 'Data kosong',
        description: 'Tidak ada data transaksi untuk dicetak.',
        type: WarungToastType.warning,
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final pdf = pw.Document();
    final formatCurrency = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    List<Map<String, dynamic>> detailedTransactions = [];
    for (var trx in transactions) {
      final items = await _getTransactionItems(trx['id']);
      final dailyNumber = await _getDailyTransactionNumber(trx);
      detailedTransactions.add({
        'transaction': trx,
        'items': items,
        'dailyNumber': dailyNumber,
      });
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  StoreSettings.instance.storeName,
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  "Laporan Riwayat Transaksi",
                  style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: 6),
                pw.Divider(thickness: 1),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                "Tanggal Cetak: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}",
                style: const pw.TextStyle(fontSize: 9),
              ),
              if (selectedRange != null)
                pw.Text(
                  "Periode: ${DateFormat('dd MMM yyyy').format(selectedRange!.start)} - ${DateFormat('dd MMM yyyy').format(selectedRange!.end)}",
                  style: const pw.TextStyle(fontSize: 9),
                ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(30),
              1: const pw.FixedColumnWidth(80),
              2: const pw.FlexColumnWidth(3),
              3: const pw.FixedColumnWidth(50),
              4: const pw.FixedColumnWidth(70),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: [
                  _tableHeader("No"),
                  _tableHeader("Tanggal"),
                  _tableHeader("Produk"),
                  _tableHeader("Qty"),
                  _tableHeader("Total"),
                ],
              ),
              ...detailedTransactions.expand((data) {
                final trx = data['transaction'];
                final items = data['items'] as List<Map<String, dynamic>>;
                final dailyNumber = data['dailyNumber'];
                final transactionDate = DateFormat(
                  'dd/MM HH:mm',
                ).format(DateTime.parse(trx['created_at']));

                List<pw.TableRow> rows = [];

                for (int i = 0; i < items.length; i++) {
                  final item = items[i];
                  final qty = item['quantity'];
                  final unit = item['unit_name'] ?? 'pcs';
                  final qtyStr = (qty is double ? qty : (qty as num).toDouble())
                      .toStringAsFixed((qty % 1 == 0) ? 0 : 1);

                  rows.add(
                    pw.TableRow(
                      children: [
                        i == 0
                            ? _tableCell(
                                "#$dailyNumber",
                                align: pw.TextAlign.center,
                              )
                            : _tableCell(""),
                        i == 0
                            ? _tableCell(
                                transactionDate,
                                align: pw.TextAlign.center,
                              )
                            : _tableCell(""),
                        _tableCell(item['name']),
                        _tableCell("$qtyStr $unit", align: pw.TextAlign.center),
                        i == 0
                            ? _tableCell(
                                formatCurrency.format(trx['total_amount']),
                                align: pw.TextAlign.right,
                              )
                            : _tableCell(""),
                      ],
                    ),
                  );
                }

                return rows;
              }),
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(""),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(""),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      "TOTAL KESELURUHAN",
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      "${totalTransactions}x",
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      formatCurrency.format(totalRevenue),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                        color: PdfColors.green700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Center(
            child: pw.Text(
              "Terima kasih - ${StoreSettings.instance.storeName}",
              style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ),
        ],
      ),
    );

    if (mounted) {
      Navigator.pop(context);
      await Printing.layoutPdf(onLayout: (format) async => pdf.save());
    }
  }

  /// ================= RINGKASAN DATA =================
  int get totalTransactions => transactions.length;

  int get totalRevenue {
    return transactions.fold<int>(
      0,
      (sum, trx) => sum + (trx['total_amount'] as int),
    );
  }

  /// ================= PILIH RANGE TANGGAL =================
  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      initialDateRange:
          selectedRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
    );

    if (picked != null) {
      setState(() {
        selectedRange = picked;
        isLoading = true;
      });
      await _loadTransactions();
    }
  }

  void _resetFilter() {
    setState(() {
      selectedRange = null;
      isLoading = true;
    });
    _loadTransactions();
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
          'Riwayat Transaksi',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(FIcons.trash2, color: Color(0xFFDC2626)),
            tooltip: 'Reset Data',
            onPressed: _confirmReset,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadTransactions,
              color: const Color(0xFFD9A638),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Info Periode
                    Container(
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
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFAF6EB),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  FIcons.calendar,
                                  color: Color(0xFFB7841E),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Periode Laporan',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF4B5563),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            selectedRange != null
                                ? '${DateFormat('dd MMM yyyy').format(selectedRange!.start)} - ${DateFormat('dd MMM yyyy').format(selectedRange!.end)}'
                                : 'Semua Transaksi',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF09090B),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: FButton(
                                  style: FButtonStyle.outline(),
                                  prefix: const Icon(
                                    FIcons.calendarRange,
                                    size: 17,
                                  ),
                                  onPress: _pickDateRange,
                                  child: Text(
                                    selectedRange != null
                                        ? 'Ubah Periode'
                                        : 'Pilih Periode',
                                  ),
                                ),
                              ),
                              if (selectedRange != null) ...[
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(
                                    FIcons.x,
                                    color: Color(0xFFDC2626),
                                  ),
                                  tooltip: 'Reset Filter',
                                  onPressed: _resetFilter,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Ringkasan
                    Row(
                      children: [
                        Expanded(
                          child: _buildSummaryCard(
                            title: 'Total Transaksi',
                            value: '$totalTransactions',
                            icon: FIcons.receipt,
                            accentColor: const Color(0xFF09090B),
                            bgColor: const Color(0xFFF3F4F6),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildSummaryCard(
                            title: 'Total Pendapatan',
                            value: formatCurrency.format(totalRevenue),
                            icon: FIcons.wallet,
                            accentColor: const Color(0xFFB7841E),
                            bgColor: const Color(0xFFFAF6EB),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Export PDF Card
                    Container(
                      padding: const EdgeInsets.all(22),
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
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFAF6EB),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              FIcons.fileText,
                              size: 36,
                              color: Color(0xFFB7841E),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Export Laporan PDF',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF09090B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            transactions.isEmpty
                                ? 'Tidak ada data untuk dicetak'
                                : 'Cetak semua transaksi dalam 1 tabel ringkas (hemat kertas)',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              color: const Color(0xFF4B5563),
                            ),
                          ),
                          const SizedBox(height: 20),
                          FButton(
                            onPress: transactions.isEmpty ? null : _exportPDF,
                            prefix: const Icon(
                              FIcons.download,
                              size: 18,
                              color: Color(0xFFF2D06B),
                            ),
                            child: const Text('Cetak Laporan PDF'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Info Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAF6EB),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            FIcons.info,
                            color: Color(0xFFB7841E),
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Laporan PDF akan menampilkan semua transaksi dalam 1 tabel ringkas dengan detail produk per transaksi.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF78350F),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: accentColor, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF09090B),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              color: const Color(0xFF4B5563),
            ),
          ),
        ],
      ),
    );
  }
}
