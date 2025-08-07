import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MemberSettingsPage extends StatelessWidget {
  final String? uidMember;
  final String? memberName;
  final VoidCallback onLogout;

  const MemberSettingsPage({
    super.key,
    required this.uidMember,
    required this.memberName,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? 'Tidak tersedia';

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // Header
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.green.shade200,
                child: Icon(Icons.person, size: 32, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      memberName ?? 'Member',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    if (uidMember != null)
                      Text(
                        "UID: $uidMember",
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.logout),
                onPressed: onLogout,
                tooltip: "Logout",
              )
            ],
          ),
          const SizedBox(height: 24),
          // Example settings toggles
          ListTile(
            leading: Icon(Icons.notifications),
            title: Text("Notifikasi"),
            trailing: Switch(
              value: true,
              onChanged: (v) {
                // implementasi nanti
              },
            ),
          ),
          ListTile(
            leading: Icon(Icons.language),
            title: Text("Bahasa"),
            subtitle: Text("Indonesia"),
            onTap: () {
              // ganti bahasa
            },
          ),
          const Spacer(),
          Text(
            "Versi Aplikasi: 1.0.0",
            style: TextStyle(color: Colors.grey[600], fontSize: 12),
          ),
        ],
      ),
    );
  }
}
