import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import 'app_config.dart';
import 'config.dart';
import 'credits.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  await AppConfig.load();
  // Fires for the restored session too, then after every sign in or out.
  supabase.auth.onAuthStateChange.listen((state) {
    if (state.session == null) {
      clearCredits();
    } else {
      refreshCredits();
    }
  }, onError: (_) {});
  runApp(MaterialApp(
    title: 'Chess Analyzer',
    debugShowCheckedModeBanner: false,
    theme: appTheme,
    home: AppConfig.blocked
        ? Scaffold(
            body: Center(
                child: Text(AppConfig.maintenance ? 'Under maintenance. Please try again later.' : 'Please update the app.')))
        : StreamBuilder(
      stream: supabase.auth.onAuthStateChange,
      builder: (_, _) => supabase.auth.currentSession == null ? const LoginScreen() : const HomeScreen(),
    ),
  ));
}
