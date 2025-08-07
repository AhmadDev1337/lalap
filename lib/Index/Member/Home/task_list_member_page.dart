import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:developer';

class TaskListMemberPage extends StatefulWidget {
  final String uidMember;
  final String uidAdmin;
  final String memberName;
  final String docId;

  const TaskListMemberPage({
    super.key,
    required this.uidMember,
    required this.uidAdmin,
    required this.memberName,
    required this.docId,
  });

  @override
  State<TaskListMemberPage> createState() => _TaskListMemberPageState();
}

class _TaskListMemberPageState extends State<TaskListMemberPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _selectedCategoryFilter = 'Semua';
  static const List<String> _categories = ['Pelayanan', 'SarPras', 'Schedule'];

  Future<void> _uploadForTask(Map<String, dynamic> task, int index) async {
    File? selectedFile;
    Uint8List? imageBytes;

    // Gunakan task id supaya unik, bukan berdasarkan index
    final String taskId = task['id'];
    final filename = '${widget.memberName}_$taskId.jpg';
    final path = 'tasks/${widget.memberName}/$filename';

    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: kIsWeb,
    );

    if (result == null) return;

    if (kIsWeb) {
      imageBytes = result.files.single.bytes;
      if (imageBytes == null) return;
    } else if (result.files.single.path != null) {
      selectedFile = File(result.files.single.path!);
      imageBytes = await FlutterImageCompress.compressWithFile(
        selectedFile.absolute.path,
        quality: 60,
        format: CompressFormat.jpeg,
      );
      if (imageBytes == null) return;
    }

    try {
      final ref = FirebaseStorage.instance.ref().child(path);
      final upload = await ref.putData(
        imageBytes!,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await upload.ref.getDownloadURL();

      final docRef = _firestore.collection('tasks').doc(widget.docId);
      await _firestore.runTransaction((tx) async {
        final snap = await tx.get(docRef);
        if (!snap.exists) return;
        final data = snap.data() as Map<String, dynamic>;
        final tasksList = ((data['tasks'] as List<dynamic>?) ?? [])
            .cast<Map<String, dynamic>>();

        final updated = tasksList.map((t) {
          if (t['id'] == taskId) {
            final copy = Map<String, dynamic>.from(t);
            copy['imageUrl'] = url;
            // jangan ubah score (tetap seperti semula)
            return copy;
          }
          return t;
        }).toList();

        tx.update(docRef, {'tasks': updated});
      });
    } catch (e) {
      log("Error upload gambar untuk task $taskId: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal upload gambar: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _firestore.collection('tasks').doc(widget.docId).snapshots();

    return Scaffold(
      appBar: AppBar(
        title: Text("Tugas Saya"),
        backgroundColor: Colors.teal,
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
            underline: SizedBox(),
            dropdownColor: Colors.teal.shade100,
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
      body: StreamBuilder<DocumentSnapshot>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }

          if (snap.hasError) {
            log('❗ Terjadi error: ${snap.error}');
            return Center(child: Text("Terjadi kesalahan."));
          }

          final docSnap = snap.data;
          if (docSnap == null || docSnap.data() == null) {
            log('❌ Tidak ada data ditemukan di snapshot.');
            return Center(child: Text("Tugas tidak ditemukan."));
          }

          final data = docSnap.data() as Map<String, dynamic>;
          log('✅ Dokumen ditemukan dengan ID: ${widget.docId}');
          log('📄 Data isi: $data');

          List<Map<String, dynamic>> tasks =
              (data['tasks'] as List<dynamic>? ?? [])
                  .cast<Map<String, dynamic>>();

          if (_selectedCategoryFilter != 'Semua') {
            tasks = tasks
                .where((t) => t['category'] == _selectedCategoryFilter)
                .toList();
          }

          if (tasks.isEmpty) return Center(child: Text("Belum ada tugas."));

          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: tasks.length,
            itemBuilder: (context, i) {
              final task = tasks[i];
              final title = task['title'] ?? '';
              final imageUrl = task['imageUrl'] as String?;
              final score = task['score'] ?? -1;
              final category = task['category'] ?? 'Tanpa Kategori';

              return Card(
                margin: EdgeInsets.only(bottom: 12),
                child: ListTile(
                  title: Text(title),
                  subtitle: Text('Kategori: $category\nSkor: $score'),
                  leading: imageUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            placeholder: (_, __) =>
                                Center(child: CircularProgressIndicator()),
                            errorWidget: (_, __, ___) =>
                                Icon(Icons.error, color: Colors.red),
                          ),
                        )
                      : Icon(Icons.image),
                  trailing: ElevatedButton(
                    child: Text(imageUrl == null ? "Upload" : "Ganti"),
                    onPressed: () => _uploadForTask(task, i),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
