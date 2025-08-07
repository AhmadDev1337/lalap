import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

import 'task_list_member_page.dart';

class MessageDetailPage extends StatefulWidget {
  final String? imageUrl;
  final String messageText;
  final String senderId;
  final String postId;
  final String messageId;

  const MessageDetailPage({
    super.key,
    this.imageUrl,
    required this.messageText,
    required this.senderId,
    required this.postId,
    required this.messageId,
  });

  @override
  State<MessageDetailPage> createState() => _MessageDetailPageState();
}

class _MessageDetailPageState extends State<MessageDetailPage> {
  String senderName = 'Memuat...';
  final TextEditingController _commentController = TextEditingController();
  final Map<String, String> _nameCache = {};
  final currentUser = FirebaseAuth.instance.currentUser;

  // Untuk komentar bergambar
  Uint8List? _pickedCommentImageBytes;
  File? _pickedCommentImageFile;
  String? _pickedCommentImageName;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    _loadSenderName();
  }

  Future<void> _loadSenderName() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('user')
          .doc(widget.senderId)
          .get();
      final data = doc.data();
      if (data != null && data.containsKey('nama')) {
        setState(() {
          senderName = data['nama'];
        });
      } else {
        setState(() {
          senderName = 'Tidak diketahui';
        });
      }
    } catch (e) {
      setState(() {
        senderName = 'Gagal memuat nama';
      });
    }
  }

  Future<String> _fetchName(String uid) async {
    if (_nameCache.containsKey(uid)) return _nameCache[uid]!;
    final doc =
        await FirebaseFirestore.instance.collection('user').doc(uid).get();
    final name = doc.data()?['nama'] ?? 'Unknown';
    _nameCache[uid] = name;
    return name;
  }

  Future<String?> _uploadCommentImage() async {
    if (_pickedCommentImageBytes == null && _pickedCommentImageFile == null) {
      return null;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final filename = _pickedCommentImageName != null
        ? 'comment_${timestamp}_${_pickedCommentImageName!}'
        : 'comment_${timestamp}.jpg';
    final storagePath =
        'comment_pict/${widget.postId}/${widget.messageId}/$filename';
    final ref = FirebaseStorage.instance.ref().child(storagePath);
    Uint8List? dataToUpload;

    if (kIsWeb && _pickedCommentImageBytes != null) {
      dataToUpload = _pickedCommentImageBytes;
    } else if (!kIsWeb && _pickedCommentImageFile != null) {
      dataToUpload = await FlutterImageCompress.compressWithFile(
        _pickedCommentImageFile!.absolute.path,
        quality: 60,
        format: CompressFormat.jpeg,
      );
    }

    if (dataToUpload == null) return null;

    final uploadTask = await ref.putData(
      dataToUpload,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return await uploadTask.ref.getDownloadURL();
  }

  Future<void> _pickCommentImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: kIsWeb,
    );
    if (result == null) return;

    _pickedCommentImageName = result.files.single.name;
    if (kIsWeb) {
      _pickedCommentImageBytes = result.files.single.bytes;
      _pickedCommentImageFile = null;
    } else if (result.files.single.path != null) {
      _pickedCommentImageFile = File(result.files.single.path!);
      _pickedCommentImageBytes = null;
    }
    setState(() {});
  }

  Future<void> _postComment() async {
    if (currentUser == null) return;
    final text = _commentController.text.trim();
    if (text.isEmpty &&
        _pickedCommentImageBytes == null &&
        _pickedCommentImageFile == null) {
      return;
    }
    setState(() {
      _posting = true;
    });

    try {
      String? imageUrl = await _uploadCommentImage();

      final userDoc = await FirebaseFirestore.instance
          .collection('user')
          .doc(currentUser!.uid)
          .get();
      final commenterName = userDoc.data()?['nama'] ?? 'Unknown';

      final commentRef = FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .collection('messages')
          .doc(widget.messageId)
          .collection('comments')
          .doc();

      await commentRef.set({
        'commenterId': currentUser!.uid,
        'commenterName': commenterName,
        'commentText': text,
        'imageUrl': imageUrl,
        'timestamp': Timestamp.now(),
      });

      // reset input
      _commentController.clear();
      _pickedCommentImageBytes = null;
      _pickedCommentImageFile = null;
      _pickedCommentImageName = null;
    } catch (e) {
      debugPrint("Error posting comment: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal kirim komentar: $e")),
      );
    } finally {
      setState(() {
        _posting = false;
      });
    }
  }

  String _formatTimestamp(Timestamp ts) {
    final dt = ts.toDate();
    return "${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
  }

  Widget _buildCommentTile(Map<String, dynamic> commentData) {
    final commenterId = commentData['commenterId'] as String? ?? '';
    final commentText = commentData['commentText'] as String? ?? '';
    final timestamp = commentData['timestamp'] as Timestamp?;
    final imageUrl = commentData['imageUrl'] as String?;

    return FutureBuilder<String>(
      future: _fetchName(commenterId),
      builder: (context, nameSnap) {
        final name = nameSnap.data ?? '...';
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: Offset(0, 2))
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // nama pengomentar
              Text(
                name,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 6),
              if (commentText.isNotEmpty)
                Text(
                  commentText,
                  style: const TextStyle(fontSize: 16),
                ),
              if (imageUrl != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    height: 200,
                    width: 200,
                    placeholder: (_, __) =>
                        Center(child: CircularProgressIndicator()),
                    errorWidget: (_, __, ___) =>
                        Icon(Icons.broken_image, color: Colors.red),
                  ),
                ),
              ],
              if (timestamp != null) ...[
                const SizedBox(height: 6),
                Text(
                  _formatTimestamp(timestamp),
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommentSection() {
    final commentsStream = FirebaseFirestore.instance
        .collection('posts')
        .doc(widget.postId)
        .collection('messages')
        .doc(widget.messageId)
        .collection('comments')
        .orderBy('timestamp', descending: false)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: commentsStream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Text("Belum ada komentar.",
                style: TextStyle(color: Colors.grey[700])),
          );
        }
        return Column(
          children: docs
              .map((d) =>
                  _buildCommentTile(Map<String, dynamic>.from(d.data() as Map)))
              .toList(),
        );
      },
    );
  }

  Widget _buildCommentInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
        color: Colors.white,
      ),
      child: Column(
        children: [
          if (_pickedCommentImageBytes != null ||
              _pickedCommentImageFile != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: kIsWeb
                        ? (_pickedCommentImageBytes != null
                            ? Image.memory(_pickedCommentImageBytes!,
                                height: 120, fit: BoxFit.cover)
                            : SizedBox())
                        : (_pickedCommentImageFile != null
                            ? Image.file(_pickedCommentImageFile!,
                                height: 120, fit: BoxFit.cover)
                            : SizedBox()),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _pickedCommentImageBytes = null;
                          _pickedCommentImageFile = null;
                          _pickedCommentImageName = null;
                        });
                      },
                      child: Container(
                        decoration: BoxDecoration(
                            color: Colors.black54, shape: BoxShape.circle),
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.close, size: 16, color: Colors.white),
                      ),
                    ),
                  )
                ],
              ),
            ),
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.image, color: Colors.green),
                onPressed: () async {
                  log("Tombol kamera diklik");
                  try {
                    await _pickCommentImage();
                  } catch (e, stack) {
                    log("Terjadi error saat pilih gambar: $e");
                    log("Stacktrace: $stack");
                  }
                },
                tooltip: "Tambah gambar",
              ),
              Expanded(
                child: TextField(
                  controller: _commentController,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: "Tulis komentar...",
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                  textInputAction: TextInputAction.newline,
                ),
              ),
              const SizedBox(width: 8),
              _posting
                  ? SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      icon: Icon(Icons.send, color: Colors.green),
                      onPressed: _postComment,
                    )
            ],
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = widget.imageUrl != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pesan'),
        backgroundColor: Colors.green,
        actions: [
          IconButton(
            icon: Icon(Icons.assignment),
            tooltip: 'Lihat Tugas Saya',
            onPressed: () async {
              final currentUid = widget.senderId; // ini adalah uidAdmin
              final currentUser = await FirebaseFirestore.instance
                  .collection('user')
                  .doc(FirebaseAuth.instance.currentUser!.uid)
                  .get();

              final memberName = currentUser.data()?['nama'] ?? 'Member';

              final docId =
                  '${widget.senderId}_${FirebaseAuth.instance.currentUser!.uid}';

              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TaskListMemberPage(
                    uidMember: FirebaseAuth.instance.currentUser!.uid,
                    uidAdmin: widget.senderId,
                    memberName: memberName,
                    docId: docId,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasImage)
                    CachedNetworkImage(
                      imageUrl: widget.imageUrl!,
                      fit: BoxFit.cover,
                      height: 250,
                      width: double.infinity,
                      placeholder: (context, url) =>
                          const Center(child: CircularProgressIndicator()),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.error, color: Colors.red),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      widget.messageText,
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  const Divider(),
                  // heading komentar
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text("Komentar",
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  _buildCommentSection(),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          _buildCommentInput(),
        ],
      ),
    );
  }
}
