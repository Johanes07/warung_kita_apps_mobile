import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:warung_kita/services/store_settings.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class StoreProfileScreen extends StatefulWidget {
  const StoreProfileScreen({super.key});

  @override
  State<StoreProfileScreen> createState() => _StoreProfileScreenState();
}

class _StoreProfileScreenState extends State<StoreProfileScreen> {
  final storeSettings = StoreSettings.instance;

  late final TextEditingController storeNameController;
  late final TextEditingController storePhoneController;
  late final TextEditingController storeAddressController;
  late final TextEditingController receiptFooterController;

  @override
  void initState() {
    super.initState();
    storeNameController = TextEditingController(text: storeSettings.storeName);
    storePhoneController =
        TextEditingController(text: storeSettings.storePhone);
    storeAddressController =
        TextEditingController(text: storeSettings.storeAddress);
    receiptFooterController =
        TextEditingController(text: storeSettings.receiptFooter);
  }

  @override
  void dispose() {
    storeNameController.dispose();
    storePhoneController.dispose();
    storeAddressController.dispose();
    receiptFooterController.dispose();
    super.dispose();
  }

  String get _previewName {
    final v = storeNameController.text.trim();
    return v.isEmpty ? 'TOKO RIZKI' : v;
  }

  String get _previewPhone => storePhoneController.text.trim();
  String get _previewAddress => storeAddressController.text.trim();
  String get _previewFooter {
    final v = receiptFooterController.text.trim();
    return v.isEmpty ? 'Terima kasih telah berbelanja!' : v;
  }

  Future<void> _saveStoreSettings() async {
    if (storeNameController.text.trim().isEmpty) {
      showWarungFeedbackSheet(
        context,
        title: 'Nama toko wajib diisi',
        description: 'Masukkan nama toko sebelum menyimpan pengaturan.',
        type: WarungToastType.warning,
      );
      return;
    }

    await storeSettings.save(
      storeName: storeNameController.text,
      storePhone: storePhoneController.text,
      storeAddress: storeAddressController.text,
      receiptFooter: receiptFooterController.text,
    );

    if (mounted) {
      showWarungFeedbackSheet(
        context,
        title: 'Profil toko disimpan!',
        description: 'Nama toko & tampilan struk berhasil diperbarui.',
        type: WarungToastType.success,
      );
    }
  }

  Future<void> _previewReceiptPdf() async {
    final pdf = pw.Document();
    final nowText = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  _previewName,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              if (_previewAddress.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Center(
                  child: pw.Text(
                    _previewAddress,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
              ],
              if (_previewPhone.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Center(
                  child: pw.Text(
                    'Telp: $_previewPhone',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
              ],
              pw.SizedBox(height: 6),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.8),
              pw.Text('No: #1 (Contoh)', style: const pw.TextStyle(fontSize: 9)),
              pw.Text(nowText, style: const pw.TextStyle(fontSize: 9)),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.8),
              pw.Text('Kopi Susu', style: const pw.TextStyle(fontSize: 9)),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '2 pcs x Rp 5.000',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                  pw.Text(
                    'Rp 10.000',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Text('Roti Bakar', style: const pw.TextStyle(fontSize: 9)),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '1 pcs x Rp 15.000',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                  pw.Text(
                    'Rp 15.000',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'TOTAL',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Rp 25.000',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TUNAI', style: const pw.TextStyle(fontSize: 9)),
                  pw.Text('Rp 50.000', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('KEMBALI', style: const pw.TextStyle(fontSize: 9)),
                  pw.Text('Rp 25.000', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.8),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  'Terima Kasih',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Center(
                child: pw.Text(
                  _previewFooter,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (_) async => pdf.save());
  }

  Widget _buildLiveReceiptPreview() {
    final nowText = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E5EA)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Preview Tampilan Struk',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF09090B),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF6EB),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Live Preview',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFB7841E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Simulasi kertas struk thermal
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              children: [
                Text(
                  _previewName,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF09090B),
                  ),
                ),
                if (_previewAddress.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    _previewAddress,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                ],
                if (_previewPhone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Telp: $_previewPhone',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  nowText,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: const Color(0xFF6B7280),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(color: Color(0xFFD1D5DB), height: 1),
                ),
                _buildSampleItemRow('Kopi Susu', '2 pcs × Rp 5.000', 'Rp 10.000'),
                const SizedBox(height: 8),
                _buildSampleItemRow(
                    'Roti Bakar', '1 pcs × Rp 15.000', 'Rp 15.000'),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(color: Color(0xFFD1D5DB), height: 1),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'TOTAL',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    Text(
                      'Rp 25.000',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFB7841E),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _previewFooter,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: const Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FButton(
            style: FButtonStyle.outline(),
            prefix: const Icon(FIcons.fileText, size: 17),
            onPress: _previewReceiptPdf,
            child: const Text('Lihat Preview PDF Struk'),
          ),
        ],
      ),
    );
  }

  Widget _buildSampleItemRow(String name, String qty, String subtotal) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF09090B),
              ),
            ),
            Text(
              qty,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                color: const Color(0xFF4B5563),
              ),
            ),
          ],
        ),
        Text(
          subtotal,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
          ),
        ),
      ],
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
          'Profil & Struk',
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
                // Form Profil Toko
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E5EA)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFAF6EB),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              FIcons.store,
                              color: Color(0xFFB7841E),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Identitas Toko',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF09090B),
                                  ),
                                ),
                                Text(
                                  'Tampil di Home, Struk, dan Laporan PDF',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: const Color(0xFF4B5563),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      FTextField(
                        controller: storeNameController,
                        label: const Text('Nama Toko'),
                        hint: 'Contoh: TOKO RIZKI',
                        textCapitalization: TextCapitalization.words,
                        onChange: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      FTextField(
                        controller: storePhoneController,
                        label: const Text('No. Telepon / WA (Struk)'),
                        hint: 'Contoh: 0813-8155-8027',
                        keyboardType: TextInputType.phone,
                        onChange: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      FTextField(
                        controller: storeAddressController,
                        label: const Text('Alamat Toko (Opsional)'),
                        hint: 'Contoh: Jl. Merdeka No. 12',
                        onChange: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      FTextField(
                        controller: receiptFooterController,
                        label: const Text('Catatan Bawah Struk'),
                        hint: 'Contoh: Terima kasih telah berbelanja!',
                        onChange: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 18),
                      FButton(
                        onPress: _saveStoreSettings,
                        prefix: const Icon(
                          FIcons.check,
                          size: 18,
                          color: Color(0xFFF2D06B),
                        ),
                        child: const Text('Simpan Profil Toko'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Live & PDF Preview Struk
                _buildLiveReceiptPreview(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
