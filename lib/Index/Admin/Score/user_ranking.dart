import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class UserRankingPage extends StatefulWidget {
  const UserRankingPage({super.key});

  @override
  State<UserRankingPage> createState() => _UserRankingPageState();
}

class _UserRankingPageState extends State<UserRankingPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late Future<List<MemberScore>> _rankingFuture;

  @override
  void initState() {
    super.initState();
    _rankingFuture = _computeRanking();
  }

  Future<List<MemberScore>> _computeRanking() async {
    final tasksSnap = await _firestore.collection('tasks').get();
    final Map<String, int> memberScores = {};

    for (final doc in tasksSnap.docs) {
      final docId = doc.id;
      final parts = docId.split('_');
      if (parts.length != 2) continue;
      final memberId = parts[1];
      final data = doc.data();
      final tasksList = (data['tasks'] as List<dynamic>? ?? []);
      int sumForThisDoc = 0;
      for (final t in tasksList) {
        if (t is Map<String, dynamic>) {
          final score = (t['score'] is int) ? t['score'] as int : 0;
          sumForThisDoc += score;
        }
      }
      memberScores[memberId] = (memberScores[memberId] ?? 0) + sumForThisDoc;
    }

    final List<MemberScore> ranking = [];
    for (final entry in memberScores.entries) {
      final uid = entry.key;
      final total = entry.value;

      final userDoc = await _firestore.collection('user').doc(uid).get();
      final userData = userDoc.data();
      final name = (userData != null && userData.containsKey('nama'))
          ? userData['nama'] as String
          : 'Tanpa Nama';

      try {
        await _firestore.collection('user').doc(uid).set({
          'score': total,
        }, SetOptions(merge: true));
      } catch (_) {}

      ranking.add(MemberScore(uid: uid, name: name, score: total));
    }

    ranking.sort((a, b) => b.score.compareTo(a.score));
    return ranking;
  }

  Future<void> _refresh() async {
    setState(() {
      _rankingFuture = _computeRanking();
    });
  }

  void _showProfilePopup(MemberScore ms, int position) {
    showDialog(
      context: context,
      builder: (context) {
        Color indicatorColor;
        double sweep;

        if (ms.score < 0) {
          indicatorColor = Colors.grey;
          sweep = 1.0; // merah penuh untuk 0
        } else if (ms.score == 0) {
          indicatorColor = Colors.red;
          sweep = 1.0; // merah penuh untuk 0
        } else if (ms.score > 0 && ms.score < 50) {
          // 1..49: masih merah sampai oranye di 50
          if (ms.score < 50) {
            indicatorColor = Colors.red;
            sweep = ms.score / 100.0; // proporsional merah
          } else {
            // fallback (tidak seharusnya)
            indicatorColor = Colors.orange;
            sweep = 0.5;
          }
        } else if (ms.score == 50) {
          indicatorColor = Colors.orange;
          sweep = 0.5;
        } else if (ms.score > 50 && ms.score < 75) {
          indicatorColor = Colors.orange;
          sweep = ms.score / 100.0; // proporsional oranye
        } else if (ms.score >= 75 && ms.score < 100) {
          indicatorColor = Colors.blue;
          sweep = ms.score / 100.0; // proporsional biru
        } else {
          // >=100
          indicatorColor = Colors.green;
          sweep = 1.0; // penuh hijau
        }

        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(260, 260),
                        painter: _CircleIndicatorPainter(
                          primaryColor: indicatorColor,
                          secondaryColor: Colors.grey.shade300,
                          sweepFraction: sweep,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.deepPurple.shade100,
                              child: const Icon(Icons.home,
                                  color: Colors.deepPurple, size: 32),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              ms.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 18),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              "Score: ${ms.score}",
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  "Posisi: #${position + 1}",
                  style: TextStyle(fontSize: 14, color: Colors.grey[800]),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 28.0, vertical: 12),
                    child: Text(
                      "Tutup",
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Ranking",
      home: Scaffold(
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
                Text("Ranking Score Member"),
              ],
            ),
          ),
          backgroundColor: Colors.deepPurple,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: "Refresh ranking",
              onPressed: _refresh,
            )
          ],
        ),
        body: FutureBuilder<List<MemberScore>>(
          future: _rankingFuture,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(child: Text("Gagal memuat ranking: ${snap.error}"));
            }
            final list = snap.data ?? [];
            if (list.isEmpty) {
              return const Center(
                  child: Text("Belum ada data member atau tugas."));
            }

            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final ms = list[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.deepPurple.shade100,
                    child: const Icon(Icons.home, color: Colors.deepPurple),
                  ),
                  title: Text(ms.name),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        ms.score.toString(),
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        "#${index + 1}",
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  onTap: () => _showProfilePopup(ms, index),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class MemberScore {
  final String uid;
  final String name;
  final int score;

  MemberScore({
    required this.uid,
    required this.name,
    required this.score,
  });
}

class _CircleIndicatorPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;
  final double sweepFraction; // between 0..1

  _CircleIndicatorPainter({
    required this.primaryColor,
    required this.secondaryColor,
    required this.sweepFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth =
        16.0; // sedikit lebih tebal supaya proporsional dengan ukuran
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - strokeWidth / 2;

    final backgroundPaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final primaryPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // gambar lingkaran dasar abu-abu
    canvas.drawCircle(center, radius, backgroundPaint);

    // gambar arc utama
    final startAngle = -90 * (3.1415926 / 180);
    final sweepAngle = 2 * 3.1415926 * sweepFraction;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle,
        sweepAngle, false, primaryPaint);
  }

  @override
  bool shouldRepaint(covariant _CircleIndicatorPainter old) {
    return old.primaryColor != primaryColor ||
        old.secondaryColor != secondaryColor ||
        old.sweepFraction != sweepFraction;
  }
}
