import 'dart:developer';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:iconly/iconly.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../Log/sign_page.dart';
import '../Score/user_ranking.dart';
import '../Setting/setting_page.dart';
import 'chat_detail_page.dart';

class HomeAdminPage extends StatefulWidget {
  const HomeAdminPage({super.key});

  @override
  State<HomeAdminPage> createState() => _HomeAdminPageState();
}

class _HomeAdminPageState extends State<HomeAdminPage> {
  String? uidAdmin;
  String searchQuery = '';
  Map<String, String> memberNameCache = {};
  String userRole = ''; // "admin", "pemda", etc.
  String currentUserName = '';

  int _selectedIndex = 0; // untuk bottom nav / tab

  static const List<String> _titles = ["Home", "Rangking", "Settings"];
  static const List<IconData> _icons = [
    Icons.home,
    Icons.addchart,
    Icons.settings
  ];

  late Future<TaskCompletionStats> _completionFuture;

  @override
  void initState() {
    super.initState();
    _loadUidAdmin();
    _completionFuture = _computeTaskCompletion();
  }

  Future<void> _loadUidAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      uidAdmin = user.uid;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('uidAdmin', uidAdmin!);

      // ambil role & nama dari Firestore
      try {
        final doc = await FirebaseFirestore.instance
            .collection('user')
            .doc(uidAdmin)
            .get();
        final data = doc.data();
        if (data != null) {
          if (data.containsKey('role')) {
            userRole = data['role'] as String;
          }
          if (data.containsKey('nama')) {
            currentUserName = data['nama'] as String;
          }
        }
      } catch (e) {}

      setState(() {});
    } else {
      final prefs = await SharedPreferences.getInstance();
      final storedUid = prefs.getString('uidAdmin');
      if (storedUid != null) {
        uidAdmin = storedUid;
        try {
          final doc = await FirebaseFirestore.instance
              .collection('user')
              .doc(uidAdmin)
              .get();
          final data = doc.data();
          if (data != null) {
            if (data.containsKey('role')) {
              userRole = data['role'] as String;
            }
            if (data.containsKey('nama')) {
              currentUserName = data['nama'] as String;
            }
          }
        } catch (e) {}
        setState(() {});
      }
    }
  }

  Stream<QuerySnapshot> _getAdminConversations() {
    if (userRole == 'pemda' || userRole == 'admin' || userRole == 'su admin') {
      return FirebaseFirestore.instance.collection('posts').snapshots();
    } else {
      return FirebaseFirestore.instance.collection('posts').snapshots();
    }
  }

  Future<String> _getMemberName(String uidMember) async {
    if (memberNameCache.containsKey(uidMember)) {
      return memberNameCache[uidMember]!;
    }
    final doc = await FirebaseFirestore.instance
        .collection('user')
        .doc(uidMember)
        .get();
    final name = doc.data()?['nama'] ?? 'Tanpa Nama';
    memberNameCache[uidMember] = name;
    return name;
  }

  Future<Map<String, int>> _fetchFacilityCounts() async {
    final snap = await FirebaseFirestore.instance.collection('user').get();
    int rs = 0, puskesmas = 0, klinik = 0;
    for (final doc in snap.docs) {
      final data = doc.data();
      final name = (data['nama'] as String? ?? '').toLowerCase();

      if (name.contains('puskesmas')) {
        puskesmas++;
      } else if (name.contains('rs') || name.contains('rumah sakit')) {
        rs++;
      } else if (name.contains('klinik')) {
        klinik++;
      }
    }
    return {
      'RS': rs,
      'Puskesmas': puskesmas,
      'Klinik': klinik,
    };
  }

  Future<TaskCompletionStats> _computeTaskCompletion() async {
    final snap = await FirebaseFirestore.instance.collection('tasks').get();
    final Map<String, List<Map<String, dynamic>>> perMember = {};

    for (final doc in snap.docs) {
      final docId = doc.id;
      final parts = docId.split('_');
      if (parts.length != 2) continue;
      final memberId = parts[1];
      final data = doc.data();
      final tasksList =
          (data['tasks'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      perMember.putIfAbsent(memberId, () => []).addAll(tasksList);
    }

    int complete = 0;
    int incomplete = 0;

    for (final entry in perMember.entries) {
      final tasks = entry.value;
      bool hasIncomplete = tasks.any((t) {
        final s = t['score'];
        if (s is int) {
          return s == -1;
        }
        return true;
      });
      if (hasIncomplete) {
        incomplete++;
      } else {
        complete++;
      }
    }

    return TaskCompletionStats(
      complete: complete,
      incomplete: incomplete,
      totalMembers: perMember.keys.length,
    );
  }

  Future<void> _refreshCompletion() async {
    setState(() {
      _completionFuture = _computeTaskCompletion();
    });
  }

  Future<void> _handleLogout() async {
    await FirebaseAuth.instance.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('uidAdmin');
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const SignPage()),
    );
  }

  void _onTabSelected(int index) {
    setState(() {
      _selectedIndex = index;
      if (index != 0) {
        searchQuery = '';
      }
    });
  }

  Widget _buildDrawer() {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.deepPurple.shade100,
                child: Icon(Icons.person, color: Colors.deepPurple),
              ),
              title: Text(currentUserName.isNotEmpty
                  ? currentUserName
                  : (uidAdmin ?? '')),
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.home),
              title: Text("Home"),
              selected: _selectedIndex == 0,
              onTap: () {
                _onTabSelected(0);
                Navigator.of(context).maybePop();
              },
            ),
            ListTile(
              leading: Icon(Icons.addchart),
              title: Text("Ranking"),
              selected: _selectedIndex == 1,
              onTap: () {
                _onTabSelected(1);
                Navigator.of(context).maybePop();
              },
            ),
            ListTile(
              leading: Icon(Icons.settings),
              title: Text("Settings"),
              selected: _selectedIndex == 2,
              onTap: () {
                _onTabSelected(2);
                Navigator.of(context).maybePop();
              },
            ),
            const Spacer(),
            ListTile(
              leading: Icon(Icons.logout),
              title: Text("Logout"),
              onTap: _handleLogout,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeContent() {
    if (uidAdmin == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _getAdminConversations(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs =
            snapshot.data!.docs.where((doc) => doc.id.contains('_')).toList();

        final futures = docs.map((doc) {
          final uidMember = doc.id.split('_').last;
          return _getMemberName(uidMember);
        }).toList();

        return FutureBuilder<List<String>>(
          future: Future.wait(futures),
          builder: (context, namesSnapshot) {
            if (!namesSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final memberNames = namesSnapshot.data!;
            final filtered = <Map<String, dynamic>>[];

            for (int i = 0; i < docs.length; i++) {
              final name = memberNames[i];
              final docSnapshot = docs[i];
              if (searchQuery.isEmpty ||
                  name.toLowerCase().contains(searchQuery)) {
                filtered.add({'doc': docSnapshot, 'name': name});
              }
            }

            if (filtered.isEmpty) {
              return Center(child: Text("Tidak ada hasil"));
            }

            return FutureBuilder<Map<String, int>>(
              future: _fetchFacilityCounts(),
              builder: (context, countSnap) {
                Widget chartSection;
                if (countSnap.connectionState == ConnectionState.waiting) {
                  chartSection = const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                } else if (countSnap.hasError) {
                  chartSection = Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text('Gagal memuat statistik fasilitas'),
                  );
                } else {
                  final counts = countSnap.data!;
                  chartSection = Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        const Text(
                          "Total Fasilitas Kesehatan",
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 160,
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: _FacilityPieChart(counts: counts),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _LegendItem(
                                      color: Colors.blue,
                                      label: 'RS',
                                      value: counts['RS'] ?? 0,
                                    ),
                                    _LegendItem(
                                      color: Colors.green,
                                      label: 'Puskesmas',
                                      value: counts['Puskesmas'] ?? 0,
                                    ),
                                    _LegendItem(
                                      color: Colors.red,
                                      label: 'Klinik',
                                      value: counts['Klinik'] ?? 0,
                                    ),
                                  ],
                                ),
                              )
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Divider(),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    await _refreshCompletion();
                    // additionally you might want to rebuild names/search but that's reactive
                  },
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(child: chartSection),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16.0, vertical: 8),
                          child: FutureBuilder<TaskCompletionStats>(
                            future: _completionFuture,
                            builder: (context, compSnap) {
                              if (compSnap.connectionState ==
                                  ConnectionState.waiting) {
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: const [
                                      CircularProgressIndicator(strokeWidth: 2),
                                      SizedBox(width: 12),
                                      Text("Menghitung penyelesaian tugas..."),
                                    ],
                                  ),
                                );
                              }
                              if (compSnap.hasError) {
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    "Gagal menghitung penyelesaian: ${compSnap.error}",
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                );
                              }
                              final stats = compSnap.data!;
                              return Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 8, horizontal: 10),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: Colors.red.shade200),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  "Selesai",
                                                  style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  "${stats.complete}",
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 8, horizontal: 10),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: Colors.red.shade200),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  "Belum",
                                                  style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  "${stats.incomplete}",
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 8, horizontal: 10),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: Colors.red.shade200),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  "Total",
                                                  style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  "${stats.totalMembers}",
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final doc =
                                filtered[index]['doc'] as QueryDocumentSnapshot;
                            final name = filtered[index]['name'] as String;
                            final uidMember = doc.id.split('_').last;

                            return GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatDetailPage(
                                      docId: doc.id,
                                      uidMember: uidMember,
                                      memberName: name,
                                      uidAdmin: uidAdmin!,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.orange[100],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  name,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            );
                          },
                          childCount: filtered.length,
                        ),
                      ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: 80), // spacing bottom
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildBody() {
    if (_selectedIndex == 1) {
      return const UserRankingPage();
    } else if (_selectedIndex == 2) {
      return SettingsPage(uidAdmin: uidAdmin);
    } else {
      return _buildHomeContent();
    }
  }

  void _showCreateConversationDialog() {
    final TextEditingController emailController = TextEditingController();
    final TextEditingController nameController = TextEditingController();
    final TextEditingController messageController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Tambah Percakapan Baru"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nama Member')),
            TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email Member')),
            TextField(
              controller: messageController,
              decoration: const InputDecoration(labelText: 'Pesan Pertama'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal")),
          ElevatedButton(
            onPressed: () async {
              await _createConversation(
                email: emailController.text.trim(),
                name: nameController.text.trim(),
                messageText: messageController.text.trim(),
              );
              Navigator.pop(context);
              _refreshCompletion();
            },
            child: const Text("Buat"),
          ),
        ],
      ),
    );
  }

  Future<void> _createConversation({
    required String email,
    required String name,
    required String messageText,
  }) async {
    if (uidAdmin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Admin ID belum tersedia, coba lagi sebentar')),
      );
      return;
    }

    try {
      final memberQuery = await FirebaseFirestore.instance
          .collection('user')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      if (memberQuery.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Member tidak ditemukan')),
        );
        return;
      }

      final uidMember = memberQuery.docs.first.id;
      final docId = '${uidAdmin}_$uidMember';

      final postDocRef =
          FirebaseFirestore.instance.collection('posts').doc(docId);
      final tasksRef =
          FirebaseFirestore.instance.collection('tasks').doc(docId);

      await postDocRef.set({
        'createdAt': FieldValue.serverTimestamp(),
        'uidAdmin': uidAdmin,
        'uidMember': uidMember,
      }, SetOptions(merge: true));

      final messageRef = postDocRef.collection('messages').doc();
      await messageRef.set({
        'messageText': messageText,
        'senderId': uidAdmin!,
        'receiverId': uidMember,
        'timestamp': Timestamp.now(),
        'imageUrl': null,
      });

      final taskSnap = await tasksRef.get();
      if (!taskSnap.exists) {
        await tasksRef.set({
          'tasks': [],
          'uidAdmin': uidAdmin,
          'uidMember': uidMember,
          'createdAt': Timestamp.now(),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Percakapan berhasil dibuat')),
      );
    } catch (e, st) {
      String message = 'Gagal membuat percakapan';
      if (e is FirebaseException) {
        message += ': ${e.code} ${e.message}';
      } else {
        message += ': $e';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (uidAdmin == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final title = _titles[_selectedIndex];

    return Scaffold(
      appBar: _selectedIndex == 0
          ? AppBar(
              title: Text("${userRole.toUpperCase()} - $title"),
              backgroundColor: Colors.deepPurple,
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(50),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cari nama faskes...',
                      prefixIcon: Icon(Icons.search),
                      fillColor: Colors.white,
                      filled: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {
                        searchQuery = val.toLowerCase();
                      });
                    },
                  ),
                ),
              ),
              actions: [
                if (kIsWeb)
                  IconButton(
                    icon: Icon(IconlyLight.logout, color: Colors.grey.shade600),
                    onPressed: _handleLogout,
                  ),
              ],
              leading: kIsWeb ? null : null,
            )
          : null,
      drawer: kIsWeb ? _buildDrawer() : null,
      body: _buildBody(),
      floatingActionButton:
          (_selectedIndex == 0 && userRole == 'admin' || userRole == 'su admin')
              ? FloatingActionButton(
                  onPressed: _showCreateConversationDialog,
                  child: const Icon(Icons.add),
                  backgroundColor: Colors.orange,
                )
              : null,
      bottomNavigationBar: kIsWeb
          ? null
          : BottomNavigationBar(
              currentIndex: _selectedIndex,
              onTap: _onTabSelected,
              items: List.generate(_titles.length, (i) {
                return BottomNavigationBarItem(
                  icon: Icon(_icons[i]),
                  label: _titles[i],
                );
              }),
            ),
    );
  }
}

/// stats untuk menyelesaikan tugas tiap member
class TaskCompletionStats {
  final int complete;
  final int incomplete;
  final int totalMembers;

  TaskCompletionStats({
    required this.complete,
    required this.incomplete,
    required this.totalMembers,
  });
}

/// Pie chart widget sederhana untuk fasilitas
class _FacilityPieChart extends StatelessWidget {
  final Map<String, int> counts; // keys: RS, Puskesmas, Klinik

  const _FacilityPieChart({required this.counts});

  @override
  Widget build(BuildContext context) {
    final rs = counts['RS'] ?? 0;
    final puskesmas = counts['Puskesmas'] ?? 0;
    final klinik = counts['Klinik'] ?? 0;
    final total = (rs + puskesmas + klinik).clamp(1, double.infinity);
    final double rsFrac = rs / total;
    final double pusFrac = puskesmas / total;
    final double klinikFrac = klinik / total;

    return CustomPaint(
      painter: _PiePainter(
        fractions: [rsFrac, pusFrac, klinikFrac],
        colors: [Colors.blue, Colors.green, Colors.red],
      ),
      child: Center(
        child: Text(
          "Total\n${(total).toInt()}",
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _PiePainter extends CustomPainter {
  final List<double> fractions;
  final List<Color> colors;

  _PiePainter({required this.fractions, required this.colors})
      : assert(fractions.length == colors.length);

  @override
  void paint(Canvas canvas, Size size) {
    final totalAngle = 2 * pi;
    double startAngle = -pi / 2;
    final radius = min(size.width, size.height) / 2;

    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );

    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < fractions.length; i++) {
      final sweep = totalAngle * fractions[i];
      paint.color = colors[i];
      canvas.drawArc(rect, startAngle, sweep, true, paint);
      startAngle += sweep;
    }

    // border circle
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.grey.shade300;
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), radius, border);
  }

  @override
  bool shouldRepaint(covariant _PiePainter old) {
    return old.fractions != fractions || old.colors != colors;
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final int value;

  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(value.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
