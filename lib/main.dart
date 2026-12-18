import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:warung_kita/Screens/Login/loginscreen.dart';
import 'package:warung_kita/Screens/Register/registerscreen.dart';
import 'package:warung_kita/Screens/Splash/splashscreen.dart';
import 'package:warung_kita/services/store_settings.dart';
import 'package:warung_kita/theme/forui_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StoreSettings.instance.load();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Warung Kita',
      debugShowCheckedModeBanner: false,
      builder: (context, child) => FTheme(
        data: buildWarungKitaTheme(),
        child: FToaster(child: child!),
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD9A638)),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),

      // Halaman awal aplikasi
      initialRoute: '/splash',

      // Daftar route yang tersedia
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
      },
    );
  }
}
