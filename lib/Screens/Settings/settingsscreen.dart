import 'dart:io';
import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/services/backup_service.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final backupService = BackupService.instance;
  List<FileSystemEntity> backupFiles = [];
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadBackupFiles();
  }

  Future<void> _loadBackupFiles() async {
    setState(() => isLoading = true);
    final files = await backupService.getBackupFiles();
    if (!mounted) return;
    setState(() {
      backupFiles = files;
      isLoading = false;
    });
  }

  Future<void> _backup() async {
    setState(() => isLoading = true);
    await backupService.backupDatabase(context);
    await _loadBackupFiles();
    if (!mounted) return;
    setState(() => isLoading = false);
  }

  Future<void> _restore() async {
    setState(() => isLoading = true);
    final success = await backupService.restoreDatabase(context);
    if (success && mounted) {
      _showRestartDialog(
        'Database berhasil di-restore. Silakan tutup dan buka kembali aplikasi.',
      );
    }
    if (!mounted) return;
    setState(() => isLoading = false);
  }

  void _showRestartDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Restart Aplikasi',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
          ),
        ),
        content: Text(
          message,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            color: const Color(0xFF4B5563),
          ),
        ),
        actions: [
          FButton(
            onPress: () {
              Navigator.pop(dialogContext);
              exit(0);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetDatabase() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              FIcons.triangleAlert,
              color: Color(0xFFDC2626),
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              'Reset Database',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF09090B),
              ),
            ),
          ],
        ),
        content: Text(
          'Ini akan menghapus SEMUA data dan membuat database baru.\n\nSemua produk, transaksi, dan user akan hilang!\n\nYakin ingin melanjutkan?',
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
                  child: const Text('Ya, Reset'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => isLoading = true);
      try {
        await DatabaseHelper.instance.recreateDatabase();

        if (mounted) {
          showWarungToast(
            context,
            title: 'Database direset!',
            description: 'Database baru telah dibuat.',
            type: WarungToastType.success,
          );

          _showRestartDialog(
            'Database berhasil direset. Silakan tutup dan buka kembali aplikasi.',
          );
        }
      } catch (e) {
        if (mounted) {
          showWarungToast(
            context,
            title: 'Gagal mereset database',
            description: '$e',
            type: WarungToastType.error,
          );
        }
      } finally {
        if (mounted) {
          setState(() => isLoading = false);
        }
      }
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildSettingSection({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF09090B),
                      ),
                    ),
                    Text(
                      subtitle,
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
          const SizedBox(height: 16),
          child,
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
          icon: const Icon(FIcons.arrowLeft, color: Color(0xFF09090B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Pengaturan',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF09090B),
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Backup Section
                  _buildSettingSection(
                    icon: FIcons.databaseBackup,
                    iconColor: const Color(0xFF09090B),
                    iconBg: const Color(0xFFF3F4F6),
                    title: 'Backup Database',
                    subtitle: 'Simpan data ke penyimpanan',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Backup database akan menyimpan semua data produk, transaksi, dan user ke folder Download.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: const Color(0xFF4B5563),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FButton(
                          onPress: _backup,
                          prefix: const Icon(
                            FIcons.download,
                            size: 18,
                            color: Color(0xFFF2D06B),
                          ),
                          child: const Text('Backup Sekarang'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Restore Section
                  _buildSettingSection(
                    icon: FIcons.folderUp,
                    iconColor: const Color(0xFFB7841E),
                    iconBg: const Color(0xFFFAF6EB),
                    title: 'Restore Database',
                    subtitle: 'Pulihkan data dari file backup',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                FIcons.triangleAlert,
                                color: Color(0xFFDC2626),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Restore akan mengganti semua data yang ada!',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: const Color(0xFF991B1B),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FButton(
                          style: FButtonStyle.outline(),
                          prefix: const Icon(FIcons.upload, size: 18),
                          onPress: _restore,
                          child: const Text('Pilih File Backup'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Reset Database Section
                  _buildSettingSection(
                    icon: FIcons.trash2,
                    iconColor: const Color(0xFFDC2626),
                    iconBg: const Color(0xFFFEF2F2),
                    title: 'Reset Database',
                    subtitle: 'Hapus semua data & buat baru',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                FIcons.triangleAlert,
                                color: Color(0xFFDC2626),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'PERHATIAN: Semua data akan hilang permanen!',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: const Color(0xFF991B1B),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Gunakan fitur ini jika:\n• Database error atau corrupt\n• Ingin mulai dari awal\n• Setelah update struktur database',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            height: 1.5,
                            color: const Color(0xFF4B5563),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FButton(
                          style: FButtonStyle.destructive(),
                          prefix: const Icon(FIcons.trash2, size: 18),
                          onPress: _resetDatabase,
                          child: const Text('Reset Database'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Backup Files List
                  Text(
                    'File Backup Tersedia',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF09090B),
                    ),
                  ),
                  const SizedBox(height: 12),
                  backupFiles.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                FIcons.folderOpen,
                                size: 44,
                                color: Color(0xFF9CA3AF),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Belum ada file backup',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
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
                          itemCount: backupFiles.length,
                          itemBuilder: (context, index) {
                            final file = backupFiles[index];
                            final stat = file.statSync();
                            final fileName = file.path.split('/').last;
                            final fileSize = _formatFileSize(stat.size);
                            final modified = DateFormat(
                              'dd MMM yyyy, HH:mm',
                            ).format(stat.modified);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFECFDF5),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: const Icon(
                                      FIcons.fileCheck,
                                      color: Color(0xFF16A34A),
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
                                          fileName,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF09090B),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '$modified • $fileSize',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            color: const Color(0xFF4B5563),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    FIcons.circleCheck,
                                    color: Color(0xFF16A34A),
                                    size: 18,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
    );
  }
}
