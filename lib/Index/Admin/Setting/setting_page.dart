import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../Log/sign_page.dart';

class SettingsPage extends StatefulWidget {
  final String? uidAdmin;

  const SettingsPage({super.key, this.uidAdmin});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _darkMode = false;
  bool _notificationsEnabled = true;
  String? _email;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPrefs();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    setState(() {
      _email = user?.email;
    });
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _darkMode = prefs.getBool('admin_dark_mode') ?? false;
      _notificationsEnabled = prefs.getBool('admin_notifications') ?? true;
    });
  }

  Future<void> _saveBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _handleLogout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('uidAdmin');
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => SignPage()),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      color: Colors.deepPurple,
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white24,
            child: Icon(Icons.person, size: 32, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Admin",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
                if (_email != null)
                  Text(
                    _email!,
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOption({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.deepPurple),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle) : null,
      trailing: trailing,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _darkMode ? Colors.black : Colors.white,
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Icon(Icons.arrow_back_ios, size: 28),
              SizedBox(
                width: 8,
              ),
              Text("Pengaturan"),
            ],
          ),
        ),
        backgroundColor: Colors.deepPurple,
      ),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: ListView(
              children: [
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    "Pengaturan",
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                _buildOption(
                  icon: Icons.brightness_6,
                  title: "Mode Gelap",
                  subtitle: "Toggle tampilan gelap",
                  trailing: Switch(
                    value: _darkMode,
                    onChanged: (v) {
                      setState(() {
                        _darkMode = v;
                      });
                      _saveBool('admin_dark_mode', v);
                      // TODO: apply theme change if needed
                    },
                  ),
                  onTap: () {},
                ),
                _buildOption(
                  icon: Icons.notifications,
                  title: "Notifikasi",
                  subtitle: "Aktifkan atau nonaktifkan",
                  trailing: Switch(
                    value: _notificationsEnabled,
                    onChanged: (v) {
                      setState(() {
                        _notificationsEnabled = v;
                      });
                      _saveBool('admin_notifications', v);
                    },
                  ),
                  onTap: () {},
                ),
                Divider(),
                _buildOption(
                  icon: Icons.logout,
                  title: "Logout",
                  onTap: _handleLogout,
                ),
                if (kIsWeb)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      "Versi Web: beberapa fitur mungkin berbeda.",
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
