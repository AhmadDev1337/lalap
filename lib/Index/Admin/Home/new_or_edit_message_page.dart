import 'dart:io';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

class NewOrEditMessagePage extends StatefulWidget {
  final String docId;
  final String uidAdmin;
  final String uidMember;
  final String memberName;
  final Map<String, dynamic>? oldMessage; // null jika pesan baru
  final String? oldMessageId; // id dokumen pesan jika edit

  const NewOrEditMessagePage({
    super.key,
    required this.docId,
    required this.uidAdmin,
    required this.uidMember,
    required this.memberName,
    this.oldMessage,
    this.oldMessageId,
  });

  @override
  State<NewOrEditMessagePage> createState() => _NewOrEditMessagePageState();
}

class _NewOrEditMessagePageState extends State<NewOrEditMessagePage> {
  final TextEditingController _controller = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _selectedImage;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.oldMessage != null) {
      _controller.text = widget.oldMessage!['messageText'] ?? '';
    }
  }

  Future<String?> _uploadImage(File file) async {
    try {
      // buat nama file unik berdasarkan timestamp dan memberName
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final filename = '${widget.memberName}_$timestamp.jpg';

      final compressedBytes = await FlutterImageCompress.compressWithFile(
        file.absolute.path,
        quality: 70,
        format: CompressFormat.jpeg,
      );

      if (compressedBytes == null) throw Exception("❌ Gagal kompres gambar");

      final ref =
          FirebaseStorage.instance.ref().child('evidence_pict/$filename');
      final uploadTask = await ref.putData(
        compressedBytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      log("❌ Gagal upload gambar: $e");
      return null;
    }
  }

  Future<void> _submit() async {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty && _selectedImage == null) return;

    setState(() => _isLoading = true);

    try {
      final messagesRef = FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.docId)
          .collection('messages');

      String? imageUrl = widget.oldMessage?['imageUrl'];
      if (_selectedImage != null) {
        final uploaded = await _uploadImage(_selectedImage!);
        if (uploaded != null) {
          imageUrl = uploaded;
        }
      }

      final payload = {
        'messageText': trimmed,
        'senderId': widget.uidAdmin,
        'receiverId': widget.uidMember,
        'timestamp': Timestamp.now(),
        'imageUrl': imageUrl,
      };

      if (widget.oldMessage != null && widget.oldMessageId != null) {
        // update existing message document
        await messagesRef.doc(widget.oldMessageId).update(payload);
      } else {
        // create new message
        await messagesRef.doc().set(payload);
      }

      Navigator.pop(context, true); // bisa return flag success
    } catch (e) {
      log("❌ Error kirim/edit pesan: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal simpan pesan: $e")),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _selectedImage = File(image.path);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.oldMessage != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Pesan' : 'Pesan Baru'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        actions: [
          GestureDetector(
            onTap: _isLoading ? null : _submit,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                color: _isLoading ? Colors.grey : Colors.blue,
              ),
              child: Text(
                isEdit ? "Simpan" : "Kirim",
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  labelText: "Isi Pesan",
                  border: OutlineInputBorder(),
                ),
                maxLines: 20,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image),
                    label: const Text("Pilih Gambar"),
                  ),
                  const SizedBox(width: 10),
                  if (_selectedImage != null)
                    const Text(
                      "Gambar dipilih",
                      style: TextStyle(color: Colors.green),
                    )
                  else if (widget.oldMessage != null &&
                      widget.oldMessage!['imageUrl'] != null)
                    const Text(
                      "Gambar lama tetap dipakai",
                      style: TextStyle(color: Colors.grey),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (_isLoading) const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
