import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'download_helper.dart'; // ⬅️ Pastikan tersedia
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

class TaskListPage extends StatefulWidget {
  final String uidAdmin;
  final String uidMember;
  final String memberName;
  final String docId;

  const TaskListPage({
    super.key,
    required this.uidAdmin,
    required this.uidMember,
    required this.memberName,
    required this.docId,
  });

  @override
  State<TaskListPage> createState() => _TaskListPageState();
}

class _TaskListPageState extends State<TaskListPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _selectedCategoryFilter = 'Semua';
  String? _currentUserRole; // "admin", "pemda", others

  static const List<String> _categories = ['Pelayanan', 'SarPras', 'Schedule'];

  @override
  void initState() {
    super.initState();
    _loadCurrentUserRole();
  }

  Future<void> _loadCurrentUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await _firestore.collection('user').doc(user.uid).get();
      final data = doc.data();
      setState(() {
        _currentUserRole = (data != null && data.containsKey('role'))
            ? (data['role'] as String)
            : null;
      });
    } catch (_) {
      setState(() {
        _currentUserRole = null;
      });
    }
  }

  bool get _isSuAdmin => _currentUserRole == 'su admin';
  bool get _isAdmin => _currentUserRole == 'admin';
  bool get _isPemda => _currentUserRole == 'pemda';

  Future<void> _addTask() async {
    final TextEditingController titleController = TextEditingController();
    String selectedCategory = _categories.first;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Tambah Tugas"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: selectedCategory,
              items: _categories
                  .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                  .toList(),
              onChanged: (val) {
                if (val != null) selectedCategory = val;
              },
              decoration: const InputDecoration(labelText: "Kategori"),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: "Deskripsi tugas"),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal")),
          ElevatedButton(
            onPressed: () async {
              final taskId = const Uuid().v4();
              final newTask = {
                'id': taskId,
                'title': titleController.text.trim(),
                'imageUrl': null,
                'score': -1,
                'category': selectedCategory,
                'timestamp': Timestamp.now(),
              };

              final taskRef = _firestore.collection('tasks').doc(widget.docId);
              await taskRef.set({
                'tasks': FieldValue.arrayUnion([newTask])
              }, SetOptions(merge: true));

              Navigator.pop(context);
            },
            child: const Text("Simpan"),
          )
        ],
      ),
    );
  }

  Future<void> _editTask(Map<String, dynamic> task) async {
    final TextEditingController titleController =
        TextEditingController(text: task['title'] ?? '');
    String selectedCategory = task['category'] ?? _categories.first;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Edit Tugas"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: selectedCategory,
              items: _categories
                  .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                  .toList(),
              onChanged: (val) {
                if (val != null) selectedCategory = val;
              },
              decoration: const InputDecoration(labelText: "Kategori"),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: "Deskripsi tugas"),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Batal")),
          ElevatedButton(
            onPressed: () async {
              final taskRef = _firestore.collection('tasks').doc(widget.docId);
              final snapshot = await taskRef.get();
              if (!snapshot.exists) return;
              final data = snapshot.data() as Map<String, dynamic>;
              final tasksList = ((data['tasks'] as List<dynamic>?) ?? [])
                  .cast<Map<String, dynamic>>();
              final index = tasksList.indexWhere((t) => t['id'] == task['id']);
              if (index == -1) return;
              final updated = Map<String, dynamic>.from(tasksList[index]);
              updated['title'] = titleController.text.trim();
              updated['category'] = selectedCategory;
              tasksList[index] = updated;
              await taskRef.update({'tasks': tasksList});
              Navigator.pop(context);
            },
            child: const Text("Simpan"),
          )
        ],
      ),
    );
  }

  Future<void> _deleteTask(Map<String, dynamic> task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Hapus Tugas"),
        content: const Text("Yakin ingin menghapus tugas ini?"),
        actions: [
          TextButton(
            child: const Text("Batal"),
            onPressed: () => Navigator.pop(context, false),
          ),
          ElevatedButton(
            child: const Text("Hapus"),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final docRef = _firestore.collection('tasks').doc(widget.docId);
      await docRef.update({
        'tasks': FieldValue.arrayRemove([task])
      });
    }
  }

  /// Toggle star: beri atau cabut. Hanya admin/pemda dan hanya jika ada imageUrl.
  Future<void> _toggleStar(Map<String, dynamic> task) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || _currentUserRole == null) return;
    if (!(_isAdmin || _isPemda || _isSuAdmin)) return;

    final docRef = _firestore.collection('tasks').doc(widget.docId);

    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(docRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() as Map<String, dynamic>;
      final tasks = ((data['tasks'] as List<dynamic>?) ?? [])
          .cast<Map<String, dynamic>>();

      final taskId = task['id'];
      if (taskId == null) return;

      final index = tasks.indexWhere((t) => t['id'] == taskId);
      if (index == -1) return;

      final target = Map<String, dynamic>.from(tasks[index]);

      if (target['imageUrl'] == null) return; // harus ada gambar dulu

      final existingVoter = target['votedBy'] as String?;
      if (existingVoter == null) {
        // beri vote
        target['score'] = 1;
        target['votedBy'] = _currentUserRole;
      } else {
        // sudah ada vote -> unclick
        target['score'] = -1;
        target.remove('votedBy');
      }

      tasks[index] = target;
      tx.update(docRef, {'tasks': tasks});
    });
  }

  @override
  Widget build(BuildContext context) {
    final showFAB = _isAdmin || _isSuAdmin; // hanya admin boleh tambah
    return Scaffold(
      appBar: AppBar(
        title: Text("${widget.memberName}"),
        backgroundColor: Colors.deepPurple,
        actions: [
          DropdownButton<String>(
            value: _selectedCategoryFilter,
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _selectedCategoryFilter = val;
                });
              }
            },
            underline: const SizedBox(),
            dropdownColor: Colors.deepPurple.shade100,
            items: ['Semua', ..._categories]
                .map((cat) => DropdownMenuItem(
                      value: cat,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(cat),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
      floatingActionButton: showFAB
          ? FloatingActionButton(
              onPressed: _addTask,
              backgroundColor: Colors.deepPurple,
              child: const Icon(Icons.add),
            )
          : null,
      body: StreamBuilder<DocumentSnapshot>(
        stream: _firestore.collection('tasks').doc(widget.docId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData)
            return const Center(child: CircularProgressIndicator());

          final data = snapshot.data!.data() as Map<String, dynamic>?;

          List<Map<String, dynamic>> tasks =
              (data?['tasks'] as List<dynamic>? ?? [])
                  .cast<Map<String, dynamic>>();

          if (_selectedCategoryFilter != 'Semua') {
            tasks = tasks
                .where((task) => task['category'] == _selectedCategoryFilter)
                .toList();
          }

          if (tasks.isEmpty) {
            return const Center(child: Text("Belum ada tugas."));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: tasks.length,
            itemBuilder: (context, i) {
              final task = tasks[i];
              final String title = task['title'] ?? 'Tanpa Judul';
              final String? imageUrl = task['imageUrl'];
              final int score = task['score'] ?? 0;
              final Timestamp? ts = task['timestamp'];
              final String category = task['category'] ?? 'Tanpa Kategori';
              final dateStr = ts != null
                  ? DateFormat('dd MMM yyyy • HH:mm').format(ts.toDate())
                  : 'Waktu tidak tersedia';

              final String? votedBy = task['votedBy'] as String?;
              final bool canStar =
                  (imageUrl != null) && (_isSuAdmin || _isAdmin || _isPemda);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(title),
                  subtitle: Text("Kategori: $category\nSkor: $score\n$dateStr"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // star icon toggle
                      GestureDetector(
                        onTap: canStar
                            ? () async {
                                await _toggleStar(task);
                              }
                            : null,
                        child: Tooltip(
                          message: votedBy != null
                              ? "Diberi oleh $votedBy (klik untuk batalkan)"
                              : (canStar
                                  ? "Berikan nilai (star)"
                                  : "Tidak bisa beri star"),
                          child: Icon(
                            Icons.star,
                            color: votedBy != null
                                ? Colors.amber
                                : (canStar
                                    ? Colors.grey
                                    : Colors.grey.shade400),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // menu tiga titik
                      PopupMenuButton<String>(
                        onSelected: (val) async {
                          if (val == 'download' && imageUrl != null) {
                            await DownloadHelper.downloadImage(
                              context: context,
                              imageUrl: imageUrl,
                              filename: 'task_${task['id']}.jpg',
                            );
                          } else if (val == 'delete') {
                            await _deleteTask(task);
                          } else if (val == 'edit' && _isAdmin || _isSuAdmin) {
                            await _editTask(task);
                          }
                        },
                        itemBuilder: (ctx) {
                          final items = <PopupMenuEntry<String>>[];
                          if (imageUrl != null) {
                            items.add(
                              const PopupMenuItem(
                                value: 'download',
                                child: Text('Unduh'),
                              ),
                            );
                          }
                          if (_isAdmin || _isSuAdmin) {
                            items.add(
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                            );
                          }
                          items.add(
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus'),
                            ),
                          );
                          return items;
                        },
                      ),
                    ],
                  ),
                  leading: imageUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            imageUrl,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.broken_image),
                          ),
                        )
                      : const Icon(Icons.task_alt),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
