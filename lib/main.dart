import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:live_chatapp/splash_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


const supabaseUrl = 'https://cifwqzhddorpkurdpayf.supabase.co';
const supabaseKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNpZndxemhkZG9ycGt1cmRwYXlmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTQ1NDY3ODIsImV4cCI6MjA3MDEyMjc4Mn0.JFwAOmdb9LXDoiudUahc_PGFwNydk2XUr_zlrOgmByg';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseKey,
  );

  await Firebase.initializeApp();
  runApp(MyApp());
}
final supabase = Supabase.instance.client;
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Live Chat App',
      theme: ThemeData.dark(),
      debugShowCheckedModeBanner: false,
      home: SplashScreen(), // ✅ this line
    );
  }
}
