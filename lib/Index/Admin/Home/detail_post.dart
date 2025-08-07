import 'dart:io';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

class MessageDetailPage extends StatefulWidget {
  final String? imageUrl;
  final String messageText;
  final String postId; // docId di koleksi posts
  final String messageId; // id pesan di subcollection messages

  const MessageDetailPage({
    super.key,
    required this.messageText,
    this.imageUrl,
    required this.postId,
    required this.messageId,
  });

  @override
  State<MessageDetailPage> createState() => _MessageDetailPageState();
}

class _MessageDetailPageState extends State<MessageDetailPage> {
  final TextEditingController _commentController = TextEditingController();
  final currentUser = FirebaseAuth.instance.currentUser;
  final Map<String, String> _nameCache = {};

  // Untuk gambar komentar
  Uint8List? _pickedImageBytes;
  String? _pickedFileName;
  bool _isUploadingCommentImage = false;

  Future<String> _fetchName(String uid) async {
    if (_nameCache.containsKey(uid)) return _nameCache[uid]!;
    final doc =
        await FirebaseFirestore.instance.collection('user').doc(uid).get();
    final name = doc.data()?['nama'] ?? 'Unknown';
    _nameCache[uid] = name;
    return name;
  }

  Future<void> _pickCommentImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: kIsWeb,
    );
    if (result != null) {
      setState(() async {
        _pickedFileName = result.files.single.name;
        if (kIsWeb) {
          _pickedImageBytes = result.files.single.bytes;
        } else if (result.files.single.path != null) {
          _pickedImageBytes =
              await PlatformFileToBytes(result.files.single); // helper below
        }
      });
    }
  }

  // Helper: kalau mobile, baca file path jadi bytes
  Future<Uint8List?> PlatformFileToBytes(PlatformFile file) async {
    if (file.path != null) {
      return await File(file.path!).readAsBytes();
    }
    return file.bytes;
  }

  Future<String?> _uploadCommentImage() async {
    if (_pickedImageBytes == null || _pickedFileName == null) return null;

    setState(() {
      _isUploadingCommentImage = true;
    });

    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = 'comment_images/${timestamp}_$_pickedFileName';
      final ref = FirebaseStorage.instance.ref().child(storagePath);

      final uploadTask = await ref.putData(
        _pickedImageBytes!,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      return await uploadTask.ref.getDownloadURL();
    } finally {
      setState(() {
        _isUploadingCommentImage = false;
      });
    }
  }

  Future<void> _postComment(String text) async {
    if ((text.trim().isEmpty) && _pickedImageBytes == null) return;
    if (currentUser == null) return;

    String? imageUrl;
    if (_pickedImageBytes != null && _pickedFileName != null) {
      imageUrl = await _uploadCommentImage();
    }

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
      'commentText': text.trim(),
      'timestamp': Timestamp.now(),
      if (imageUrl != null) 'imageUrl': imageUrl,
    });

    _commentController.clear();
    setState(() {
      _pickedImageBytes = null;
      _pickedFileName = null;
    });
  }

  String _formatTimestamp(Timestamp ts) {
    final dt = ts.toDate();
    return "${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
  }

  Widget _buildCommentTile(Map<String, dynamic> commentData) {
    final commenterName = commentData['commenterName'] as String? ?? '...';
    final commentText = commentData['commentText'] as String? ?? '';
    final timestamp = commentData['timestamp'] as Timestamp?;
    final imageUrl = commentData['imageUrl'] as String?;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Text(
            commenterName,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 4),
          if (commentText.isNotEmpty)
            Text(
              commentText,
              style: const TextStyle(fontSize: 16),
            ),
          if (imageUrl != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: kIsWeb
                  ? Image.network(
                      imageUrl,
                      height: 200,
                      width: 200,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.broken_image, size: 48),
                    )
                  : CachedNetworkImage(
                      imageUrl: imageUrl,
                      height: 200,
                      width: 200,
                      placeholder: (_, __) =>
                          Center(child: CircularProgressIndicator()),
                      errorWidget: (_, __, ___) =>
                          Icon(Icons.broken_image, size: 48),
                    ),
            )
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

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
        color: Colors.white,
      ),
      child: Column(
        children: [
          if (_pickedFileName != null)
            Row(
              children: [
                Icon(Icons.image, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    "Gambar siap: $_pickedFileName",
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close),
                  onPressed: () {
                    setState(() {
                      _pickedFileName = null;
                      _pickedImageBytes = null;
                    });
                  },
                )
              ],
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(
                    hintText: "Tulis komentar...",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                      gapPadding: 0,
                    ),
                    fillColor: Colors.grey[100],
                    filled: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onSubmitted: (v) => _postComment(v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(Icons.image, color: Colors.deepPurple),
                onPressed: _pickCommentImage,
                tooltip: "Tambahkan gambar",
              ),
              _isUploadingCommentImage
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      icon: Icon(Icons.send, color: Colors.deepPurple),
                      onPressed: () => _postComment(_commentController.text),
                    ),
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

  Widget _buildImage(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
        child: widget.imageUrl == null
            ? Container(color: Colors.grey[300])
            : kIsWeb
                ? Image.network(
                    widget.imageUrl!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (_, __, ___) =>
                        Center(child: Icon(Icons.broken_image, size: 48)),
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Center(child: CircularProgressIndicator());
                    },
                  )
                : CachedNetworkImage(
                    imageUrl: widget.imageUrl!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    placeholder: (_, __) =>
                        Center(child: CircularProgressIndicator()),
                    errorWidget: (_, __, ___) =>
                        Center(child: Icon(Icons.broken_image, size: 48)),
                  ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = widget.imageUrl != null;
    return Scaffold(
      appBar: AppBar(
        title: Text("Detail Pesan"),
        backgroundColor: Colors.deepPurple,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasImage) _buildImage(context),
                  // message text
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      widget.messageText,
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  const Divider(),
                  // komentar heading
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      "Komentar",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  _buildCommentSection(),
                  const SizedBox(height: 80), // space for input
                ],
              ),
            ),
          ),
          _buildInputArea(),
        ],
      ),
    );
  }
}
