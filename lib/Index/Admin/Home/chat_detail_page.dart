import 'dart:io';
import 'dart:developer';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'dart:typed_data';

import 'detail_post.dart'; // pesan detail sekarang
import 'json_model.dart';
import 'new_or_edit_message_page.dart';
import 'tasks_list_page.dart';

class ChatDetailPage extends StatefulWidget {
  final String docId;
  final String uidMember;
  final String uidAdmin;
  final String memberName;

  const ChatDetailPage({
    super.key,
    required this.docId,
    required this.uidMember,
    required this.uidAdmin,
    required this.memberName,
  });

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  final currentUser = FirebaseAuth.instance.currentUser;
  String? userRole;

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final uid = currentUser?.uid;
    if (uid == null) return;
    final userDoc =
        await FirebaseFirestore.instance.collection('user').doc(uid).get();
    if (userDoc.exists) {
      setState(() {
        userRole = userDoc.data()?['role'];
      });
    }
  }

  Future<void> _addMessage(BuildContext context) async {
    final TextEditingController messageController = TextEditingController();
    File? selectedImage;
    Uint8List? imageBytes;
    String? fileName;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text("Tambah Pesan + Gambar"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: messageController,
                decoration: const InputDecoration(labelText: "Isi Pesan"),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.photo),
                label:
                    Text(fileName == null ? "Pilih Gambar" : "Gambar Terpilih"),
                onPressed: () async {
                  FilePickerResult? result =
                      await FilePicker.platform.pickFiles(
                    type: FileType.image,
                    withData: kIsWeb,
                  );

                  if (result != null) {
                    fileName = result.files.single.name;

                    if (kIsWeb) {
                      imageBytes = result.files.single.bytes;
                    } else if (result.files.single.path != null) {
                      selectedImage = File(result.files.single.path!);
                    }

                    setState(() {});
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Batal")),
            ElevatedButton(
              onPressed: () async {
                String? imageUrl;

                if ((kIsWeb && imageBytes != null && fileName != null) ||
                    (selectedImage != null && fileName != null)) {
                  imageUrl = await _uploadImage(
                    file: selectedImage,
                    imageBytes: imageBytes,
                    filename: fileName!,
                  );
                }

                final senderId = currentUser!.uid;
                final receiverId = (senderId == widget.uidAdmin)
                    ? widget.uidMember
                    : widget.uidAdmin;

                final msgCollection = FirebaseFirestore.instance
                    .collection('posts')
                    .doc(widget.docId)
                    .collection('messages');

                final newMsgRef = msgCollection.doc(); // auto id

                await newMsgRef.set({
                  'messageText': messageController.text.trim(),
                  'senderId': senderId,
                  'receiverId': receiverId,
                  'timestamp': Timestamp.now(),
                  'imageUrl': imageUrl,
                });

                Navigator.pop(context);
              },
              child: const Text("Kirim"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteMessage(
      String messageId, Map<String, dynamic> msgData) async {
    if (msgData['senderId'] != currentUser?.uid &&
        userRole != 'admin' &&
        userRole != 'su admin') {
      log("⛔ Tidak punya izin untuk menghapus pesan ini.");
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Hapus Pesan"),
        content: const Text("Yakin ingin menghapus pesan ini?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(_, false),
              child: const Text("Batal")),
          ElevatedButton(
              onPressed: () => Navigator.pop(_, true),
              child: const Text("Hapus")),
        ],
      ),
    );
    if (confirm != true) return;

    final msgDocRef = FirebaseFirestore.instance
        .collection('posts')
        .doc(widget.docId)
        .collection('messages')
        .doc(messageId);

    try {
      if (msgData['imageUrl'] != null) {
        try {
          final ref = FirebaseStorage.instance.refFromURL(msgData['imageUrl']);
          await ref.delete();
          log("🗑️ Gambar terhapus dari storage.");
        } catch (e) {
          log("⚠️ Gagal hapus gambar dari storage: $e");
        }
      }

      await msgDocRef.delete();
      log("✅ Pesan berhasil dihapus.");
    } catch (e) {
      log("❌ Error saat menghapus pesan: $e");
    }
  }

  // Ganti fungsi _editMessage menjadi:
  Future<void> _editMessage(BuildContext context, String messageId,
      Map<String, dynamic> oldMsg) async {
    if (oldMsg['senderId'] != currentUser?.uid &&
        userRole != 'admin' &&
        userRole != 'su admin') {
      log("⛔ Tidak punya izin untuk mengedit pesan ini.");
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewOrEditMessagePage(
          docId: widget.docId,
          uidAdmin: widget.uidAdmin,
          uidMember: widget.uidMember,
          memberName: widget.memberName,
          oldMessage: oldMsg,
          oldMessageId:
              messageId, // **penting: kirim ID lama supaya update, bukan buat baru**
        ),
      ),
    ).then((didUpdate) {
      if (didUpdate == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pesan berhasil diperbarui')),
        );
      }
    });
  }

  Future<String> _uploadImage({
    File? file,
    Uint8List? imageBytes,
    required String filename,
  }) async {
    final ref = FirebaseStorage.instance.ref().child('evidence_pict/$filename');

    Uint8List? dataToUpload;

    if (kIsWeb && imageBytes != null) {
      dataToUpload = imageBytes;
    } else if (file != null) {
      dataToUpload = await FlutterImageCompress.compressWithFile(
        file.absolute.path,
        quality: 50,
        format: CompressFormat.jpeg,
      );
    }

    if (dataToUpload == null) {
      throw Exception("❌ Gagal menyiapkan data gambar");
    }

    final uploadTask = await ref.putData(
      dataToUpload,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    return await uploadTask.ref.getDownloadURL();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("List Laporan"),
        actions: [
          IconButton(
            icon: const Icon(Icons.task, color: Colors.black),
            tooltip: "Lihat Tugas",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TaskListPage(
                    docId: widget.docId,
                    uidAdmin: widget.uidAdmin,
                    uidMember: widget.uidMember,
                    memberName: widget.memberName,
                  ),
                ),
              );
            },
          )
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.orange,
        child: const Icon(Icons.add),
        onPressed: () => _addMessage(context),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('posts')
            .doc(widget.docId)
            .collection('messages')
            .orderBy('timestamp')
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;

          if (docs.isEmpty) return const Center(child: Text("Belum ada pesan"));

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final msg = Map<String, dynamic>.from(doc.data() as Map);
              final isAuthorized = msg['senderId'] == currentUser?.uid ||
                  userRole == 'admin' ||
                  userRole == 'su admin';

              final messageId = doc.id;

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MessageDetailPage(
                        postId: widget.docId,
                        messageId: messageId,
                        imageUrl: msg['imageUrl'],
                        messageText: msg['messageText'] ?? '',
                      ),
                    ),
                  );
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (msg['imageUrl'] != null)
                              Container(
                                height: 100,
                                width: 100,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: Colors.grey[300],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: kIsWeb
                                      ? Image.network(
                                          msg['imageUrl'],
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  const Icon(Icons.error,
                                                      color: Colors.red),
                                          loadingBuilder:
                                              (context, child, progress) {
                                            if (progress == null) return child;
                                            return const Center(
                                                child:
                                                    CircularProgressIndicator());
                                          },
                                        )
                                      : CachedNetworkImage(
                                          imageUrl: msg['imageUrl'],
                                          fit: BoxFit.cover,
                                          placeholder: (context, url) =>
                                              const Center(
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          ),
                                          errorWidget: (context, url, error) =>
                                              const Icon(Icons.error,
                                                  color: Colors.red),
                                        ),
                                ),
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                msg['messageText'] ?? '',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // menu tiga titik hanya jika pengirim
                      if (isAuthorized)
                        PopupMenuButton<String>(
                          onSelected: (val) async {
                            if (val == 'edit') {
                              await _editMessage(context, messageId, msg);
                            } else if (val == 'delete') {
                              await _deleteMessage(messageId, msg);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus'),
                            ),
                          ],
                        ),
                    ],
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
