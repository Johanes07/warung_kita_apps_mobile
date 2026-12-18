import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class BackupService {
  static final BackupService instance = BackupService._init();
  BackupService._init();

  final dbHelper = DatabaseHelper.instance;

  /// Request storage permission
  Future<bool> _requestPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.storage.request();
      if (status.isDenied) {
        final manageStatus = await Permission.manageExternalStorage.request();
        return manageStatus.isGranted;
      }
      return status.isGranted;
    }
    return true;
  }

  Future<Directory?> _getBackupDirectory() async {
    if (Platform.isAndroid) {
      final downloadsDir = Directory('/storage/emulated/0/Download');
      if (await downloadsDir.exists()) {
        return downloadsDir;
      }
      return await getExternalStorageDirectory();
    }
    return await getApplicationDocumentsDirectory();
  }

  /// Backup database + foto produk ke file .zip di folder Download
  Future<String?> backupDatabase(BuildContext context) async {
    try {
      final hasPermission = await _requestPermission();
      if (!hasPermission) {
        if (context.mounted) {
          showWarungToast(
            context,
            title: 'Izin ditolak',
            description: 'Izin penyimpanan diperlukan untuk backup.',
            type: WarungToastType.error,
          );
        }
        return null;
      }

      final db = await dbHelper.database;
      final dbFile = File(db.path);

      if (!await dbFile.exists()) {
        throw Exception('Database file not found');
      }

      final backupDir = await _getBackupDirectory();
      if (backupDir == null) {
        throw Exception('Could not access storage directory');
      }

      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final backupFileName = 'warung_kita_backup_$timestamp.zip';
      final backupPath = join(backupDir.path, backupFileName);

      // Kumpulkan semua path gambar dari tabel products & product_units
      final Set<String> imagePaths = {};
      final products = await db.query('products', columns: ['image_path']);
      for (final row in products) {
        final img = row['image_path']?.toString();
        if (img != null && img.isNotEmpty) {
          imagePaths.add(img);
        }
      }

      final units = await db.query('product_units', columns: ['image_path']);
      for (final row in units) {
        final img = row['image_path']?.toString();
        if (img != null && img.isNotEmpty) {
          imagePaths.add(img);
        }
      }

      // Buat arsip ZIP berisi database.db + folder images/
      final archive = Archive();

      final dbBytes = await dbFile.readAsBytes();
      archive.addFile(ArchiveFile('database.db', dbBytes.length, dbBytes));

      int photoCount = 0;
      final Set<String> addedNames = {};
      for (final imgPath in imagePaths) {
        final imgFile = File(imgPath);
        if (await imgFile.exists()) {
          final fileName = basename(imgPath);
          if (addedNames.add(fileName)) {
            final bytes = await imgFile.readAsBytes();
            archive.addFile(
              ArchiveFile('images/$fileName', bytes.length, bytes),
            );
            photoCount++;
          }
        }
      }

      final zipBytes = ZipEncoder().encode(archive);
      await File(backupPath).writeAsBytes(zipBytes);

      if (context.mounted) {
        showWarungToast(
          context,
          title: 'Backup berhasil!',
          description:
              'Database & $photoCount foto disimpan ke ${backupDir.path}',
          type: WarungToastType.success,
          duration: const Duration(seconds: 5),
        );
      }

      return backupPath;
    } catch (e) {
      if (context.mounted) {
        showWarungToast(
          context,
          title: 'Gagal backup',
          description: '$e',
          type: WarungToastType.error,
        );
      }
      return null;
    }
  }

  /// Restore database (+ foto jika format .zip) dari file backup
  Future<bool> restoreDatabase(BuildContext context) async {
    File? tempExtractedDb;
    Archive? zipArchive;

    try {
      final hasPermission = await _requestPermission();
      if (!hasPermission) {
        if (context.mounted) {
          showWarungToast(
            context,
            title: 'Izin ditolak',
            description: 'Izin penyimpanan diperlukan untuk restore.',
            type: WarungToastType.error,
          );
        }
        return false;
      }

      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
      );

      if (result == null || result.files.single.path == null) {
        return false;
      }

      final pickedFile = File(result.files.single.path!);
      final lowerPath = pickedFile.path.toLowerCase();

      if (!lowerPath.endsWith('.zip') && !lowerPath.endsWith('.db')) {
        if (context.mounted) {
          showWarungToast(
            context,
            title: 'Format tidak didukung',
            description: 'Pilih file backup berformat .zip atau .db',
            type: WarungToastType.error,
          );
        }
        return false;
      }

      if (!await pickedFile.exists()) {
        throw Exception('File tidak ditemukan');
      }

      File dbSourceFile;

      if (lowerPath.endsWith('.zip')) {
        final bytes = await pickedFile.readAsBytes();
        zipArchive = ZipDecoder().decodeBytes(bytes);

        final dbEntry = zipArchive.findFile('database.db');
        if (dbEntry == null) {
          throw Exception('File database.db tidak ditemukan di dalam arsip');
        }

        final tempDir = await getTemporaryDirectory();
        tempExtractedDb = File(
          join(
            tempDir.path,
            'restore_temp_${DateTime.now().millisecondsSinceEpoch}.db',
          ),
        );
        await tempExtractedDb.writeAsBytes(dbEntry.content as List<int>);
        dbSourceFile = tempExtractedDb;
      } else {
        dbSourceFile = pickedFile;
      }

      // Validasi struktur database
      final isValid = await _validateDatabaseStructure(dbSourceFile);
      if (!isValid && context.mounted) {
        showWarungToast(
          context,
          title: 'Struktur database berbeda',
          description: 'Database akan otomatis dimigrasi setelah restore.',
          type: WarungToastType.warning,
          duration: const Duration(seconds: 4),
        );
      }

      if (context.mounted) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Konfirmasi Restore',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF09090B),
              ),
            ),
            content: Text(
              'Restore database akan mengganti semua data yang ada. '
              'Pastikan Anda sudah backup data saat ini.\n\nLanjutkan?',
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
                      onPress: () => Navigator.pop(dialogContext, true),
                      child: const Text('Ya, Restore'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        if (confirm != true) {
          return false;
        }
      }

      final db = await dbHelper.database;
      final dbPath = db.path;

      await db.close();
      await Future.delayed(const Duration(milliseconds: 500));

      final dbFile = File(dbPath);
      final tempBackupPath = '$dbPath.temp_backup';
      if (await dbFile.exists()) {
        await dbFile.copy(tempBackupPath);
      }

      try {
        await dbSourceFile.copy(dbPath);

        final tempBackup = File(tempBackupPath);
        if (await tempBackup.exists()) {
          await tempBackup.delete();
        }
      } catch (e) {
        final tempBackup = File(tempBackupPath);
        if (await tempBackup.exists()) {
          await tempBackup.copy(dbPath);
          await tempBackup.delete();
        }
        throw Exception('Gagal menyalin file database: $e');
      }

      // Reinitialize database (akan trigger migration jika perlu)
      dbHelper.resetDatabaseInstance();
      final restoredDb = await dbHelper.database;

      // Jika backup berupa .zip, ekstrak semua foto ke appDir & perbarui path di DB
      if (zipArchive != null) {
        final appDir = await getApplicationDocumentsDirectory();
        final Set<String> restoredFileNames = {};

        for (final entry in zipArchive.files) {
          if (entry.isFile && entry.name.startsWith('images/')) {
            final fileName = basename(entry.name);
            if (fileName.isEmpty) continue;
            final targetFile = File(join(appDir.path, fileName));
            await targetFile.writeAsBytes(entry.content as List<int>);
            restoredFileNames.add(fileName);
          }
        }

        // Remap image_path di tabel products & product_units ke direktori device saat ini
        if (restoredFileNames.isNotEmpty) {
          await _remapImagePaths(restoredDb, 'products', appDir.path);
          await _remapImagePaths(restoredDb, 'product_units', appDir.path);
        }
      }

      if (context.mounted) {
        showWarungToast(
          context,
          title: 'Restore berhasil!',
          description: 'Database dan foto produk berhasil dipulihkan.',
          type: WarungToastType.success,
          duration: const Duration(seconds: 5),
        );
      }

      return true;
    } catch (e) {
      if (context.mounted) {
        showWarungToast(
          context,
          title: 'Gagal restore',
          description: '$e',
          type: WarungToastType.error,
          duration: const Duration(seconds: 5),
        );
      }
      return false;
    } finally {
      if (tempExtractedDb != null && await tempExtractedDb.exists()) {
        await tempExtractedDb.delete();
      }
    }
  }

  /// Memperbarui image_path ke folder dokumen perangkat saat ini
  Future<void> _remapImagePaths(
    Database db,
    String table,
    String appDirPath,
  ) async {
    final rows = await db.query(table, columns: ['id', 'image_path']);
    for (final row in rows) {
      final oldPath = row['image_path']?.toString();
      if (oldPath == null || oldPath.isEmpty) continue;

      final fileName = oldPath.split(RegExp(r'[/\\]')).last;
      final newPath = join(appDirPath, fileName);
      if (await File(newPath).exists()) {
        await db.update(
          table,
          {'image_path': newPath},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
  }

  /// Validate database structure
  Future<bool> _validateDatabaseStructure(File dbFile) async {
    try {
      final db = await openDatabase(dbFile.path, readOnly: true);

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );

      final tableNames = tables.map((t) => t['name'] as String).toList();

      final requiredTables = [
        'users',
        'products',
        'transactions',
        'transaction_items',
      ];

      for (final table in requiredTables) {
        if (!tableNames.contains(table)) {
          await db.close();
          return false;
        }
      }

      await db.close();
      return true;
    } catch (e) {
      debugPrint('Error validating database: $e');
      return false;
    }
  }

  /// Get list of backup files (.zip dan .db)
  Future<List<FileSystemEntity>> getBackupFiles() async {
    try {
      final backupDir = await _getBackupDirectory();
      if (backupDir == null) return [];

      final files = backupDir.listSync().where((file) {
        final lower = file.path.toLowerCase();
        return file.path.contains('warung_kita_backup') &&
            (lower.endsWith('.zip') || lower.endsWith('.db'));
      }).toList();

      files.sort(
        (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
      );

      return files;
    } catch (e) {
      return [];
    }
  }
}
