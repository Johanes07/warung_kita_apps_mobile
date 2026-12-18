import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  /// Fungsi register user
  Future<void> registerUser() async {
    final name = nameController.text.trim();
    final username = usernameController.text.trim();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();

    if (name.isEmpty ||
        username.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      if (mounted) {
        showWarungFeedbackSheet(
          context,
          title: 'Data belum lengkap',
          description: 'Semua field wajib diisi!',
          type: WarungToastType.warning,
        );
      }
      return;
    }

    if (password != confirmPassword) {
      if (mounted) {
        showWarungFeedbackSheet(
          context,
          title: 'Password tidak cocok',
          description: 'Password dan konfirmasi harus sama.',
          type: WarungToastType.error,
        );
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final db = await DatabaseHelper.instance.database;

      /// Cek apakah username sudah terdaftar
      final existingUser = await db.query(
        'users',
        where: 'username = ?',
        whereArgs: [username],
      );

      if (existingUser.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
        if (mounted) {
          showWarungFeedbackSheet(
            context,
            title: 'Username sudah terdaftar',
            description: 'Gunakan username lain untuk mendaftar.',
            type: WarungToastType.warning,
          );
        }
        return;
      }

      /// Simpan user baru
      await db.insert('users', {
        'name': name,
        'username': username,
        'password': password,
      });

      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        await showWarungFeedbackSheet(
          context,
          title: 'Registrasi berhasil!',
          description: 'Akun dibuat, silakan login untuk melanjutkan.',
          type: WarungToastType.success,
          buttonText: 'Lanjut Login',
        );

        /// Pindah ke halaman login
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/login');
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        showWarungFeedbackSheet(
          context,
          title: 'Gagal registrasi',
          description: '$e',
          type: WarungToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo bersih tanpa lingkaran glow
                  Center(
                    child: Image.asset(
                      'assets/logoapps/LOGOAPPS.png',
                      width: 72,
                      height: 72,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Buat Akun Baru',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF09090B),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Daftar untuk mulai menggunakan Warung Kita',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      height: 1.45,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Form tanpa border card kaku
                  FTextField(
                    controller: nameController,
                    label: const Text('Nama Lengkap'),
                    hint: 'Masukkan nama lengkap',
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    prefixBuilder: (context, style, states) => const Padding(
                      padding: EdgeInsetsDirectional.only(start: 14, end: 4),
                      child: Icon(
                        FIcons.idCard,
                        size: 20,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  FTextField(
                    controller: usernameController,
                    label: const Text('Username'),
                    hint: 'Masukkan username',
                    textInputAction: TextInputAction.next,
                    prefixBuilder: (context, style, states) => const Padding(
                      padding: EdgeInsetsDirectional.only(start: 14, end: 4),
                      child: Icon(
                        FIcons.user,
                        size: 20,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  FTextField.password(
                    controller: passwordController,
                    label: const Text('Password'),
                    hint: 'Buat password',
                    textInputAction: TextInputAction.next,
                    prefixBuilder: (context, style, obscure, states) =>
                        const Padding(
                      padding: EdgeInsetsDirectional.only(start: 14, end: 4),
                      child: Icon(
                        FIcons.lock,
                        size: 20,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  FTextField.password(
                    controller: confirmPasswordController,
                    label: const Text('Konfirmasi Password'),
                    hint: 'Ulangi password',
                    textInputAction: TextInputAction.done,
                    onSubmit: (_) {
                      if (!_isLoading) {
                        registerUser();
                      }
                    },
                    prefixBuilder: (context, style, obscure, states) =>
                        const Padding(
                      padding: EdgeInsetsDirectional.only(start: 14, end: 4),
                      child: Icon(
                        FIcons.shieldCheck,
                        size: 20,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),

                  FButton(
                    onPress: _isLoading ? null : registerUser,
                    prefix: _isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            FIcons.userPlus,
                            size: 20,
                            color: Color(0xFFF2D06B),
                          ),
                    child: Text(_isLoading ? 'Mendaftar...' : 'Register'),
                  ),
                  const SizedBox(height: 22),

                  // Link kembali ke Login
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Sudah punya akun? ',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                      GestureDetector(
                        onTap: () =>
                            Navigator.pushReplacementNamed(context, '/login'),
                        child: Text(
                          'Masuk',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFB7841E),
                          ),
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
}
