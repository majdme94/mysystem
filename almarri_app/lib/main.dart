import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'widgets/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login_screen.dart';
import 'orders_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isLoggedIn = prefs.getBool('is_logged_in') ?? false;

  runApp(
    AlMarriApp(
      startScreen: isLoggedIn ? const OrdersScreen() : const LoginScreen(),
    ),
  );
}

class AlMarriApp extends StatelessWidget {
  final Widget startScreen;
  const AlMarriApp({super.key, required this.startScreen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'نظام المري للشحن',
      theme: AlMarriTheme.themeData(),
      builder: (context, child) {
        return Directionality(textDirection: TextDirection.rtl, child: child!);
      },
      home: startScreen,
    );
  }
}
