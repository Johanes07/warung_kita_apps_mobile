import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:warung_kita/Screens/Home/homescreen.dart';
import 'package:warung_kita/Screens/Register/registerscreen.dart';
import 'package:warung_kita/db/database_helper.dart';
import 'package:warung_kita/utils/toast_helper.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  /// === Fungsi Login ===
  Future<void> loginUser() async {
    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    // Validasi input
    if (username.isEmpty || password.isEmpty) {
      showWarungFeedbackSheet(
        context,
        title: 'Data belum lengkap',
        description: 'Username dan password harus diisi!',
        type: WarungToastType.warning,
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final db = await DatabaseHelper.instance.database;

      // Query dengan username
      final result = await db.query(
        'users',
        where: 'username = ? AND password = ?',
        whereArgs: [username, password],
      );

      debugPrint("Hasil login: $result"); // Debugging

      setState(() {
        _isLoading = false;
      });

      if (result.isNotEmpty) {
        final int userId = result.first['id'] as int;

        if (mounted) {
          await showWarungFeedbackSheet(
            context,
            title: 'Login berhasil!',
            description: 'Selamat datang kembali di Warung Kita.',
            type: WarungToastType.success,
            buttonText: 'Masuk ke Beranda',
          );
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => HomeScreen(userId: userId),
              ),
            );
          }
        }
      } else {
        if (mounted) {
          showWarungFeedbackSheet(
            context,
            title: 'Login gagal',
            description: 'Username atau password salah.',
            type: WarungToastType.error,
          );
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo bersih tanpa lingkaran glow
                  Center(
                    child: Image.asset(
                      'assets/logoapps/LOGOAPPS.png',
                      width: 84,
                      height: 84,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Heading & Subtitle besar dan jelas
                  Text(
                    'Selamat Datang',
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
                    'Masuk ke Warung Kita untuk kelola kasir & stok harianmu',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      height: 1.45,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                  const SizedBox(height: 36),

                  // Form tanpa border card kaku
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
                  const SizedBox(height: 20),

                  FTextField.password(
                    controller: passwordController,
                    label: const Text('Password'),
                    hint: 'Masukkan password',
                    textInputAction: TextInputAction.done,
                    onSubmit: (_) {
                      if (!_isLoading) {
                        loginUser();
                      }
                    },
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
                  const SizedBox(height: 28),

                  FButton(
                    onPress: _isLoading ? null : loginUser,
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
                            FIcons.logIn,
                            size: 20,
                            color: Color(0xFFF2D06B),
                          ),
                    child: Text(_isLoading ? 'Memproses...' : 'Masuk'),
                  ),
                  const SizedBox(height: 24),

                  // Link Register
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Belum punya akun? ',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const RegisterScreen(),
                            ),
                          );
                        },
                        child: Text(
                          'Daftar Sekarang',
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
