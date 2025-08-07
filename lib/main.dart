import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'Index/Admin/Home/home_page.dart';
import 'Index/Log/sign_page.dart';
import 'Index/Member/Home/home_page.dart';
import 'Index/Su Admin/home_suadmin_page.dart';

// Optional: Pisahkan konfigurasi agar rapi (bisa juga langsung di sini)
const FirebaseOptions firebaseWebOptions = FirebaseOptions(
  apiKey: "AIzaSyCW_LkwaPPa6w1KRcVtg0jgAuFnZV7ADYQ",
  authDomain: "jimly-es-1337.firebaseapp.com",
  projectId: "jimly-es-1337",
  storageBucket: "jimly-es-1337.appspot.com",
  messagingSenderId: "230272862213",
  appId: "1:230272862213:web:ee6db6f6520163f1a2746c",
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Inisialisasi Firebase sesuai platform
    if (kIsWeb) {
      await Firebase.initializeApp(options: firebaseWebOptions);
    } else {
      await Firebase
          .initializeApp(); // Android/iOS akan ambil dari file konfigurasi otomatis
    }

    runApp(const MyApp());
  } catch (e, stack) {
    // Tangani error saat Firebase gagal inisialisasi
    runApp(ErrorApp(error: e.toString()));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<Widget> _getStartPage() async {
    final user = FirebaseAuth.instance.currentUser;
    final prefs = await SharedPreferences.getInstance();
    final role = prefs.getString('userRole'); // 'admin' atau 'member'

    if (user != null) {
      if (role == 'su admin') {
        return const HomeSuAdminPage();
      } else if (role == 'admin' || role == 'pemda') {
        return const HomeAdminPage();
      } else if (role == 'member') {
        return const HomeMemberPage();
      }
    }
    return const SignPage();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MATA',
      home: FutureBuilder<Widget>(
        future: _getStartPage(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingPage();
          } else if (snapshot.hasError) {
            return ErrorPage(error: snapshot.error.toString());
          } else {
            return snapshot.data!;
          }
        },
      ),
    );
  }
}

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.green,
      body: Center(
        child: CircularProgressIndicator(color: Colors.white),
      ),
    );
  }
}

class ErrorApp extends StatelessWidget {
  final String error;
  const ErrorApp({required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: ErrorPage(error: error),
    );
  }
}

class ErrorPage extends StatelessWidget {
  final String error;
  const ErrorPage({required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.red.shade50,
      appBar: AppBar(title: const Text("Startup Error")),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            error,
            style: const TextStyle(color: Colors.red),
          ),
        ),
      ),
    );
  }
}
