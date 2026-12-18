import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:warung_kita/Screens/Cashier/cashierscreen.dart';
import 'package:warung_kita/Screens/History/historyscreen.dart';
import 'package:warung_kita/Screens/Income/incomescreen.dart';
import 'package:warung_kita/Screens/Login/loginscreen.dart';
import 'package:warung_kita/Screens/Settings/settingsscreen.dart';
import 'package:warung_kita/Screens/Settings/store_profile_screen.dart';
import 'package:warung_kita/Screens/stock/stockscreen.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/services/printer_service.dart';
import 'package:warung_kita/services/store_settings.dart';
import 'package:warung_kita/utils/motion_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class HomeScreen extends StatefulWidget {
  final int userId;

  const HomeScreen({super.key, required this.userId});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final dbHelper = DatabaseHelper.instance;
  final printerService = PrinterService();

  int totalProducts = 0;
  int totalTransactions = 0;
  int todayIncome = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkAndResetIncome();
    _loadDashboardData();
    _initializePrinter();
  }

  /// Inisialisasi printer saat pertama kali buka aplikasi
  Future<void> _initializePrinter() async {
    await printerService.initPrinter();

    // Tampilkan dialog untuk koneksi printer
    if (printerService.devices.isNotEmpty) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _showPrinterConnectionDialog();
        }
      });
    }
  }

  /// Dialog untuk koneksi printer
  void _showPrinterConnectionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF6EB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  FIcons.printer,
                  size: 20,
                  color: Color(0xFFB7841E),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Koneksi Printer',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF09090B),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih printer Bluetooth untuk digunakan di aplikasi:',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: const Color(0xFF4B5563),
                ),
              ),
              const SizedBox(height: 16),
              if (printerService.devices.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Belum ada perangkat printer yang dipasangkan.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                )
              else
                ...printerService.devices.map((device) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: const Color(0xFFF8F8FA),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          Navigator.pop(dialogContext);
                          await _connectToPrinter(device);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                FIcons.bluetooth,
                                size: 18,
                                color: Color(0xFF09090B),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  device.name ?? 'Unknown',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF09090B),
                                  ),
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
                    ),
                  );
                }),
            ],
          ),
          actions: [
            FButton(
              style: FButtonStyle.ghost(),
              onPress: () => Navigator.pop(dialogContext),
              child: const Text('Lewati'),
            ),
          ],
        );
      },
    );
  }

  /// Koneksi ke printer
  Future<void> _connectToPrinter(BluetoothDevice device) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final success = await printerService.connectPrinter(device);

    if (mounted) {
      Navigator.pop(context);

      if (success) {
        setState(() {});
        showWarungToast(
          context,
          title: 'Printer terhubung',
          description: device.name ?? 'Perangkat siap digunakan',
          type: WarungToastType.success,
        );
      } else {
        showWarungToast(
          context,
          title: 'Gagal terhubung',
          description: 'Tidak dapat terhubung ke ${device.name ?? 'printer'}',
          type: WarungToastType.error,
        );
      }
    }
  }

  /// Mengecek apakah hari sudah berganti
  Future<void> _checkAndResetIncome() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final lastDate = prefs.getString('last_open_date');

    if (lastDate == null || lastDate != today) {
      setState(() {
        todayIncome = 0;
        totalTransactions = 0;
      });
      await prefs.setString('last_open_date', today);
    }
  }

  /// Navigasi ke halaman lain lalu auto-refresh ringkasan saat kembali
  Future<void> _navigateAndRefresh(
    Widget page, {
    BuildContext? originContext,
  }) async {
    await Navigator.push(
      context,
      WarungExpandRoute(
        originContext: originContext,
        builder: (context) => page,
      ),
    );
    if (mounted) {
      await _loadDashboardData();
    }
  }

  /// Load data dashboard
  Future<void> _loadDashboardData() async {
    final db = await dbHelper.database;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final products = await db.rawQuery(
      'SELECT COUNT(*) as count FROM products',
    );
    final transactions = await db.rawQuery(
      'SELECT COUNT(*) as count FROM transactions WHERE DATE(created_at) = ?',
      [today],
    );
    final income = await db.rawQuery(
      'SELECT SUM(total_amount) as total FROM transactions WHERE DATE(created_at) = ?',
      [today],
    );

    setState(() {
      totalProducts = products.first['count'] as int;
      totalTransactions = transactions.first['count'] as int;
      todayIncome = (income.first['total'] != null)
          ? income.first['total'] as int
          : 0;
      isLoading = false;
    });
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Konfirmasi Logout',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun ini?',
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
                  onPress: () async {
                    await printerService.disconnectPrinter();
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                    if (mounted) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const LoginScreen(),
                        ),
                      );
                    }
                  },
                  child: const Text('Logout'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
      body: SafeArea(
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadDashboardData,
                color: const Color(0xFFD9A638),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Header
                      Row(
                        children: [
                          Image.asset(
                            'assets/logoapps/LOGOAPPS.png',
                            width: 42,
                            height: 42,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AnimatedBuilder(
                              animation: StoreSettings.instance,
                              builder: (context, _) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      StoreSettings.instance.storeName,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF09090B),
                                        letterSpacing: -0.3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      'Warung Kita POS',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12.5,
                                        color: const Color(0xFF4B5563),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          _buildHeaderIcon(
                            icon: FIcons.printer,
                            iconColor: printerService.connected
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF09090B),
                            bgColor: printerService.connected
                                ? const Color(0xFFDCFCE7)
                                : Colors.white,
                            onTap: () {
                              if (printerService.connected) {
                                _showPrinterStatusDialog();
                              } else {
                                _showPrinterConnectionDialog();
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildHeaderIcon(
                            icon: FIcons.settings,
                            onTap: () =>
                                _navigateAndRefresh(const SettingsScreen()),
                          ),
                          const SizedBox(width: 8),
                          _buildHeaderIcon(
                            icon: FIcons.logOut,
                            iconColor: const Color(0xFFDC2626),
                            onTap: _logout,
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // Status Printer Card (Interactive)
                      Container(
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
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              if (printerService.connected) {
                                _showPrinterStatusDialog();
                              } else {
                                _showPrinterConnectionDialog();
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: printerService.connected
                                          ? const Color(0xFFECFDF5)
                                          : const Color(0xFFFAF6EB),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      FIcons.printer,
                                      size: 20,
                                      color: printerService.connected
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFB7841E),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          printerService.connected
                                              ? 'Printer Terhubung'
                                              : 'Printer Belum Terhubung',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF09090B),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          printerService.connected
                                              ? (printerService
                                                      .selectedDevice?.name ??
                                                  'Siap mencetak struk')
                                              : 'Tap untuk menghubungkan Bluetooth',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            color: const Color(0xFF4B5563),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: printerService.connected
                                          ? const Color(0xFFECFDF5)
                                          : const Color(0xFF09090B),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (printerService.connected) ...[
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF16A34A),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        Text(
                                          printerService.connected
                                              ? 'Aktif'
                                              : 'Sambung',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: printerService.connected
                                                ? const Color(0xFF166534)
                                                : const Color(0xFFF2D06B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Ringkasan Hari Ini
                      Text(
                        'Ringkasan Hari Ini',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF09090B),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Hero Card Pemasukan Hari Ini
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF09090B),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pemasukan Hari Ini',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFFA1A1AA),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    formatCurrency.format(todayIncome),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFFF2D06B),
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF27272A),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                FIcons.wallet,
                                size: 24,
                                color: Color(0xFFF2D06B),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Produk & Transaksi
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              title: 'Total Produk',
                              value: totalProducts.toString(),
                              icon: FIcons.package,
                              accentColor: const Color(0xFF09090B),
                              bgColor: const Color(0xFFF3F4F6),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatCard(
                              title: 'Transaksi Hari Ini',
                              value: totalTransactions.toString(),
                              icon: FIcons.receipt,
                              accentColor: const Color(0xFFB7841E),
                              bgColor: const Color(0xFFFAF6EB),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 26),

                      // Menu Utama
                      Text(
                        'Menu Utama',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF09090B),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 12),

                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.15,
                        children: [
                          _buildMenuTile(
                            icon: FIcons.boxes,
                            label: 'Stok Produk',
                            subtitle: 'Kelola barang & stok',
                            accentColor: const Color(0xFF09090B),
                            bgColor: const Color(0xFFF3F4F6),
                            onTap: (tileContext) => _navigateAndRefresh(
                              const StockScreen(),
                              originContext: tileContext,
                            ),
                          ),
                          _buildMenuTile(
                            icon: FIcons.shoppingCart,
                            label: 'Kasir',
                            subtitle: 'Catat penjualan cepat',
                            accentColor: const Color(0xFFB7841E),
                            bgColor: const Color(0xFFFAF6EB),
                            onTap: (tileContext) => _navigateAndRefresh(
                              const CashierScreen(),
                              originContext: tileContext,
                            ),
                          ),
                          _buildMenuTile(
                            icon: FIcons.history,
                            label: 'Riwayat',
                            subtitle: 'Struk & transaksi',
                            accentColor: const Color(0xFF09090B),
                            bgColor: const Color(0xFFF3F4F6),
                            onTap: (tileContext) => _navigateAndRefresh(
                              const HistoryScreen(),
                              originContext: tileContext,
                            ),
                          ),
                          _buildMenuTile(
                            icon: FIcons.trendingUp,
                            label: 'Pemasukan',
                            subtitle: 'Laporan pendapatan',
                            accentColor: const Color(0xFFB7841E),
                            bgColor: const Color(0xFFFAF6EB),
                            onTap: (tileContext) => _navigateAndRefresh(
                              const IncomeScreen(),
                              originContext: tileContext,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Menu Profil & Struk
                      Builder(
                        builder: (cardContext) => WarungPressScale(
                          haptic: true,
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => Navigator.push(
                                context,
                                WarungExpandRoute(
                                  originContext: cardContext,
                                  builder: (context) =>
                                      const StoreProfileScreen(),
                                ),
                              ),
                              child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F4F6),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: const Icon(
                                    FIcons.store,
                                    size: 22,
                                    color: Color(0xFF09090B),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Profil & Struk',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF09090B),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Ubah nama toko & preview tampilan struk',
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
                                  size: 18,
                                  color: Color(0xFF9CA3AF),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildHeaderIcon({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = const Color(0xFF09090B),
    Color bgColor = Colors.white,
  }) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, size: 19, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildStatCard({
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
              fontSize: 22,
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

  Widget _buildMenuTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color accentColor,
    required Color bgColor,
    required void Function(BuildContext tileContext) onTap,
  }) {
    return Builder(
      builder: (tileContext) => WarungPressScale(
        haptic: true,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onTap(tileContext),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, size: 24, color: accentColor),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF09090B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Dialog status printer
  void _showPrinterStatusDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Status Printer',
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
              Row(
                children: [
                  const Icon(
                    FIcons.circleCheck,
                    color: Color(0xFF16A34A),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Terhubung ke perangkat:',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  printerService.selectedDevice?.name ?? 'Unknown',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF09090B),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FButton(
                  style: FButtonStyle.outline(),
                  onPress: () async {
                    Navigator.pop(dialogContext);
                    final success = await printerService.testPrint();
                    if (mounted) {
                      showWarungToast(
                        context,
                        title: success
                            ? 'Test print berhasil!'
                            : 'Test print gagal!',
                        description: success
                            ? 'Struk uji coba telah dicetak.'
                            : 'Periksa koneksi atau kertas printer.',
                        type: success
                            ? WarungToastType.success
                            : WarungToastType.error,
                      );
                    }
                  },
                  child: const Text('Test Print'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FButton(
                        style: FButtonStyle.destructive(),
                        onPress: () async {
                          Navigator.pop(dialogContext);
                          await printerService.disconnectPrinter();
                          if (mounted) {
                            setState(() {});
                            showWarungToast(
                              context,
                              title: 'Printer terputus',
                              type: WarungToastType.info,
                            );
                          }
                        },
                        child: const Text('Putuskan'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FButton(
                        onPress: () => Navigator.pop(dialogContext),
                        child: const Text('OK'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
