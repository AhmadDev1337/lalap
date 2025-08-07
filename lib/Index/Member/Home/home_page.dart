import 'dart:developer';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:iconly/iconly.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../Log/sign_page.dart';
import 'message_detail_page.dart';
import 'settings_page.dart';
import 'task_list_member_page.dart';

class HomeMemberPage extends StatefulWidget {
  const HomeMemberPage({super.key});

  @override
  State<HomeMemberPage> createState() => _HomeMemberPageState();
}

class _HomeMemberPageState extends State<HomeMemberPage> {
  String? uidMember;
  String? memberName;
  int _selectedIndex = 0; // 0 = pesan, 1 = tugas, 2 = settings

  @override
  void initState() {
    super.initState();
    _loadMemberData();
  }

  Future<void> _loadMemberData() async {
    final user = FirebaseAuth.instance.currentUser;
    final prefs = await SharedPreferences.getInstance();

    if (user != null) {
      uidMember = user.uid;
      await prefs.setString('uidMember', uidMember!);
    } else {
      uidMember = prefs.getString('uidMember');
    }

    if (uidMember != null) {
      log("👤 UID Member saat ini: $uidMember");

      final doc = await FirebaseFirestore.instance
          .collection('user')
          .doc(uidMember)
          .get();

      memberName = doc.data()?['nama'];
      log("👤 Nama Member: $memberName");

      setState(() {});
    }
  }

  Future<void> _handleLogout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('userRole');
    await FirebaseAuth.instance.signOut();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const SignPage()),
    );
  }

  bool _isForThisMember(String docId) {
    final parts = docId.split('_');
    return parts.length == 2 && parts[1] == uidMember;
  }

  Widget _buildMessagesTab() {
    if (uidMember == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('posts').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
              child: Text("Terjadi kesalahan saat mengambil data"));
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;
        final filtered = docs.where((doc) {
          return _isForThisMember(doc.id);
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text("Belum ada pesan dari admin"));
        }

        return ListView(
          padding: const EdgeInsets.all(10),
          children: [
            ...filtered.expand((postDoc) {
              final postId = postDoc.id;

              return [
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('posts')
                      .doc(postId)
                      .collection('messages')
                      .orderBy('timestamp')
                      .snapshots(),
                  builder: (context, msgSnap) {
                    if (msgSnap.hasError) return const SizedBox();
                    if (!msgSnap.hasData) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final messageDocs = msgSnap.data!.docs;
                    if (messageDocs.isEmpty) return const SizedBox();

                    return Column(
                      children: messageDocs.map((msgDoc) {
                        final msg =
                            Map<String, dynamic>.from(msgDoc.data() as Map);
                        final messageText = msg['messageText'] ?? '';
                        final imageUrl = msg['imageUrl'] as String?;
                        final senderId = msg['senderId'] ?? '';
                        final timestamp =
                            (msg['timestamp'] as Timestamp?)?.toDate() ??
                                DateTime.now();
                        final formattedDate =
                            DateFormat('yyyy-MM-dd HH:mm:ss').format(timestamp);
                        final messageId = msgDoc.id;

                        return GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MessageDetailPage(
                                  postId: postId,
                                  messageId: messageId,
                                  imageUrl: imageUrl,
                                  messageText: messageText,
                                  senderId: senderId,
                                ),
                              ),
                            );
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                                vertical: 8, horizontal: 8),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (imageUrl != null)
                                  Container(
                                    height: 100,
                                    width: 100,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(
                                        imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                          return const Icon(Icons.error,
                                              color: Colors.grey);
                                        },
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        messageText,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.start,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Icon(
                                            IconlyLight.time_circle,
                                            color: Colors.grey,
                                            size: 17,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            formattedDate,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ];
            }),
          ],
        );
      },
    );
  }

  Widget _buildTasksTab() {
    if (uidMember == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('posts').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text("Error"));
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());

        final docs = snapshot.data!.docs;
        final filtered = docs.where((doc) => _isForThisMember(doc.id)).toList();
        if (filtered.isEmpty) {
          return const Center(child: Text("Tidak ada percakapan untuk tugas"));
        }

        // Ambil percakapan pertama saja
        final postDoc = filtered.first;
        final postId = postDoc.id;
        final parts = postId.split('_');
        final adminId = parts.isNotEmpty ? parts[0] : '';
        final docIdForTask = '${adminId}_$uidMember';

        // memberName sudah dimuat di state, fallback jika null
        final effectiveMemberName = memberName ?? 'Member';

        return TaskListMemberPage(
          uidMember: uidMember!,
          uidAdmin: adminId,
          memberName: effectiveMemberName,
          docId: docIdForTask,
        );
      },
    );
  }

  Widget _buildSettingsTab() {
    return MemberSettingsPage(
      uidMember: uidMember,
      memberName: memberName,
      onLogout: _handleLogout,
    );
  }

  bool get _useBottomNav => !kIsWeb;

  @override
  Widget build(BuildContext context) {
    if (uidMember == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final titles = ["Pesan", "Tugas", "Pengaturan"];
    final title = titles[_selectedIndex];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _selectedIndex == 0
          ? AppBar(
              backgroundColor: Colors.green,
              title: Text("MEMBER - $title"),
              actions: [
                if (kIsWeb)
                  GestureDetector(
                    onTap: _handleLogout,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Icon(
                        IconlyLight.logout,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
              ],
            )
          : null,
      body: _selectedIndex == 0
          ? _buildMessagesTab()
          : _selectedIndex == 1
              ? _buildTasksTab()
              : _buildSettingsTab(),
      bottomNavigationBar: _useBottomNav
          ? BottomNavigationBar(
              currentIndex: _selectedIndex,
              onTap: (v) => setState(() => _selectedIndex = v),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.message),
                  label: "Pesan",
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.task),
                  label: "Tugas",
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.settings),
                  label: "Pengaturan",
                ),
              ],
            )
          : null,
    );
  }
}
