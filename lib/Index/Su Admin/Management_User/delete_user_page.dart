import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  bool _deleteAuthUser = false;
  bool _busyUid = false;

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    setState(() {
      _searching = true;
      _results = [];
    });
    try {
      final lower = query.toLowerCase();
      final snap = await FirebaseFirestore.instance
          .collection('user')
          .get(); // pagination / optimization bisa ditambahkan nanti

      final filtered = snap.docs.where((d) {
        final data = d.data();
        final name = (data['nama'] as String? ?? '').toLowerCase();
        return name.contains(lower);
      }).map((d) {
        final data = d.data();
        return {
          'uid': d.id,
          'nama': data['nama'] ?? '',
          'email': data['email'] ?? '',
          'role': data['role'] ?? '',
        };
      }).toList();

      setState(() {
        _results = filtered;
      });
    } catch (e) {
      log("Error search user: $e");
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Gagal cari user: $e")));
      }
    } finally {
      setState(() {
        _searching = false;
      });
    }
  }

  Future<void> _deleteWholeAccount(Map<String, dynamic> user) async {
    final uid = user['uid'] as String;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Hapus Akun"),
        content: Text(
            "Kamu akan menghapus akun ${user['nama']} beserta semua posts dan tasks terkait. Ini tidak bisa dibatalkan. Lanjutkan?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Batal")),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Hapus")),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() {
      _busyUid = true;
    });

    final batch = FirebaseFirestore.instance.batch();

    try {
      // 1. Hapus user document
      final userRef = FirebaseFirestore.instance.collection('user').doc(uid);
      batch.delete(userRef);

      // 2. Hapus posts di mana dia admin atau member
      final postsByAdmin = await FirebaseFirestore.instance
          .collection('posts')
          .where('uidAdmin', isEqualTo: uid)
          .get();
      for (final doc in postsByAdmin.docs) {
        batch.delete(doc.reference);
      }

      final postsByMember = await FirebaseFirestore.instance
          .collection('posts')
          .where('uidMember', isEqualTo: uid)
          .get();
      for (final doc in postsByMember.docs) {
        batch.delete(doc.reference);
      }

      // 3. Hapus tasks di mana dia admin atau member
      final tasksByAdmin = await FirebaseFirestore.instance
          .collection('tasks')
          .where('uidAdmin', isEqualTo: uid)
          .get();
      for (final doc in tasksByAdmin.docs) {
        batch.delete(doc.reference);
      }

      final tasksByMember = await FirebaseFirestore.instance
          .collection('tasks')
          .where('uidMember', isEqualTo: uid)
          .get();
      for (final doc in tasksByMember.docs) {
        batch.delete(doc.reference);
      }

      // Commit batch
      await batch.commit();

      // 4. (Opsional) Hapus dari FirebaseAuth jika dipilih
      if (_deleteAuthUser) {
        try {
          // untuk menghapus akun Auth, perlu sign in sebagai user tersebut or gunakan Admin SDK.
          // Di client-side tidak bisa langsung menghapus user lain tanpa token khusus.
          // Jadi di sini kita hanya mencoba jika current logged user adalah yang bersangkutan.
          final current = FirebaseAuth.instance.currentUser;
          if (current != null && current.uid == uid) {
            await current.delete();
          } else {
            // Tidak bisa hapus Auth user lain dari client normal.
            log("Tidak bisa menghapus FirebaseAuth user selain yang login sekarang.");
          }
        } catch (e) {
          log("Gagal hapus auth user: $e");
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Akun ${user['nama']} berhasil dihapus")));
      // refresh list
      _search(_searchController.text);
    } catch (e) {
      log("Error deleting account: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Gagal hapus akun: ${e.toString()}")));
      }
    } finally {
      setState(() {
        _busyUid = false;
      });
    }
  }

  Widget _buildResultCard(Map<String, dynamic> user) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: ListTile(
        leading: CircleAvatar(child: Icon(Icons.person)),
        title: Text(user['nama'] ?? ''),
        subtitle: Text("${user['email']} • ${user['role']}"),
        trailing: ElevatedButton.icon(
          icon: const Icon(
            Icons.delete,
            color: Colors.white,
          ),
          label: const Text(
            "Hapus",
            style: TextStyle(
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              padding: EdgeInsets.symmetric(horizontal: 12)),
          onPressed: _busyUid
              ? null
              : () {
                  _deleteWholeAccount(user);
                },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchSubmitted(String v) => _search(v);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Hapus Akun"),
        backgroundColor: Colors.deepPurple,
      ),
      body: Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _onSearchSubmitted,
                    decoration: InputDecoration(
                      hintText: "Cari nama user...",
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed:
                      _searching ? null : () => _search(_searchController.text),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple),
                  child: _searching
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          "Cari",
                          style: TextStyle(color: Colors.white),
                        ),
                )
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Checkbox(
                  value: _deleteAuthUser,
                  onChanged: (v) {
                    setState(() {
                      _deleteAuthUser = v ?? false;
                    });
                  },
                ),
                const Expanded(
                  child: Text(
                      "Hapus juga akun Firebase Auth (hanya jika sedang login sebagai user tersebut)"),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: _searching
                        ? const Text("Mencari...")
                        : const Text("Tidak ada hasil, ketik dan pencet cari"),
                  )
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, i) {
                      final user = _results[i];
                      return _buildResultCard(user);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
