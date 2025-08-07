// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:iconly/iconly.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Admin/Home/home_page.dart';
import '../Log/sign_page.dart';
import 'Management_User/delete_user_page.dart';
import 'Management_User/register_user_page.dart';

class HomeSuAdminPage extends StatefulWidget {
  const HomeSuAdminPage({super.key});

  @override
  State<HomeSuAdminPage> createState() => _HomeSuAdminPageState();
}

class _HomeSuAdminPageState extends State<HomeSuAdminPage> {
  String? _name;
  bool _loading = true;
  String? _uid;

  late Future<RoleCounts> _roleCountsFuture;

  @override
  void initState() {
    super.initState();
    _initialize();
    _roleCountsFuture = _fetchRoleCounts();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _uid = user.uid;
      final cachedName = prefs.getString('suadmin_name');
      if (cachedName != null) {
        setState(() {
          _name = cachedName;
          _loading = false;
        });
      }
      await _loadCurrentUserName(forceRefresh: true);
    } else {
      final storedUid = prefs.getString('suadmin_uid');
      final storedName = prefs.getString('suadmin_name');
      if (storedUid != null) {
        _uid = storedUid;
        setState(() {
          _name = storedName ?? 'SU Admin';
          _loading = false;
        });
        await _loadCurrentUserName(forceRefresh: true);
      } else {
        setState(() {
          _name = 'Tidak terautentikasi';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadCurrentUserName({bool forceRefresh = false}) async {
    try {
      if (_uid == null) return;
      final prefs = await SharedPreferences.getInstance();
      if (!forceRefresh) {
        final cached = prefs.getString('suadmin_name');
        if (cached != null) {
          setState(() {
            _name = cached;
            _loading = false;
          });
          return;
        }
      }

      final doc =
          await FirebaseFirestore.instance.collection('user').doc(_uid).get();
      final data = doc.data();
      final nama = (data != null && data.containsKey('nama'))
          ? data['nama'] as String
          : 'Tanpa Nama';

      await prefs.setString('suadmin_name', nama);
      if (_uid != null) await prefs.setString('suadmin_uid', _uid!);

      setState(() {
        _name = nama;
        _loading = false;
      });
    } catch (e) {
      log("Error load SU admin name: $e");
      if (!mounted) return;
      setState(() {
        _name = 'Gagal memuat nama';
        _loading = false;
      });
    }
  }

  Future<RoleCounts> _fetchRoleCounts() async {
    final col = FirebaseFirestore.instance.collection('user');

    final adminQuery = await col.where('role', isEqualTo: 'admin').get();
    final pemdaQuery = await col.where('role', isEqualTo: 'pemda').get();
    final memberQuery = await col.where('role', isEqualTo: 'member').get();

    return RoleCounts(
      admin: adminQuery.docs.length,
      pemda: pemdaQuery.docs.length,
      member: memberQuery.docs.length,
    );
  }

  Future<void> _refreshRoleCounts() async {
    setState(() {
      _roleCountsFuture = _fetchRoleCounts();
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('uidSuAdmin');
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => SignPage()),
    );
  }

  Widget _buildStatCard(String label, int count, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color,
              child: Icon(icon, color: Colors.white, size: 20),
              radius: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    count.toString(),
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color.darken()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Text(
                    _loading
                        ? "SU Admin"
                        : (_name != null && _name!.isNotEmpty
                            ? "Hi, ${_name!}"
                            : "Hi, SU Admin"),
                    style: const TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.verified_sharp,
                      size: 20, color: Colors.blue),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "Logout",
            onPressed: _logout,
          )
        ],
        backgroundColor: Colors.deepPurple,
      ),
      body: Center(
        child: _loading
            ? const CircularProgressIndicator()
            : SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: Colors.deepPurple.shade100,
                      child: const Icon(Icons.admin_panel_settings,
                          size: 44, color: Colors.deepPurple),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _name ?? 'Tanpa Nama',
                      style: const TextStyle(
                          fontSize: 26, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Role: SU Admin",
                      style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Statistik Global",
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder<RoleCounts>(
                      future: _roleCountsFuture,
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const SizedBox(
                            height: 100,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snap.hasError) {
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child:
                                Text("Gagal memuat statistik: ${snap.error}"),
                          );
                        }
                        final counts = snap.data!;
                        return Row(
                          children: [
                            _buildStatCard("Admin", counts.admin, Colors.purple,
                                IconlyLight.profile),
                            _buildStatCard("Pemda", counts.pemda, Colors.teal,
                                IconlyLight.chart),
                            _buildStatCard("Member", counts.member,
                                Colors.orange, IconlyLight.user),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    // setelah bagian "Dashboard dan kontrol khusus..."
                    const SizedBox(height: 32),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SuAdminRegisterPage()),
                        ).then((_) => _refreshRoleCounts());
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.purple.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.person_add,
                                size: 32, color: Colors.deepPurple),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text("Daftarkan akun baru",
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold)),
                                  SizedBox(height: 4),
                                  Text(
                                      "Buat akun member/admin/pemda dari sini"),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, size: 16),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const DeleteAccountPage()),
                        ).then((_) => _refreshRoleCounts());
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.person_remove,
                                size: 32, color: Colors.red),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text("Hapus akun",
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold)),
                                  SizedBox(height: 4),
                                  Text(
                                      "Hapus akun member/admin/pemda dari sini"),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, size: 16),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => HomeAdminPage()),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.admin_panel_settings,
                                size: 32, color: Colors.green),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: const [
                                  Text("Dashboard admin",
                                      style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold)),
                                  SizedBox(height: 4),
                                  Text("Manajemen kepesertaan"),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, size: 16),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      "Dashboard dan kontrol khusus bisa ditambahkan di sini",
                      style: TextStyle(fontSize: 14, color: Colors.black54),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class RoleCounts {
  final int admin;
  final int pemda;
  final int member;

  RoleCounts({
    required this.admin,
    required this.pemda,
    required this.member,
  });
}

extension _ColorContrast on Color {
  Color darken([double amount = .2]) {
    final f = 1 - amount;
    return Color.fromARGB(
      alpha,
      (red * f).clamp(0, 255).toInt(),
      (green * f).clamp(0, 255).toInt(),
      (blue * f).clamp(0, 255).toInt(),
    );
  }
}
