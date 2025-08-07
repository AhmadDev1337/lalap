import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:universal_html/html.dart'
    as html; // cross-platform shim; actual download only on web

class DownloadHelper {
  static Future<void> downloadImage({
    required BuildContext context,
    required String imageUrl,
    required String filename,
  }) async {
    try {
      String finalUrl = imageUrl;

      // Jika bukan URL lengkap, anggap itu path di Firebase Storage dan ambil downloadURL
      if (!_looksLikeUrl(imageUrl)) {
        final ref = FirebaseStorage.instance.ref(imageUrl);
        finalUrl = await ref.getDownloadURL();
      }

      if (kIsWeb) {
        _downloadForWeb(finalUrl, filename);
        _showSnack(context, "Mengunduh gambar via browser");
        return;
      }

      // Mobile: simpan ke application documents (lebih aman, gak perlu permission)
      final dir = await getApplicationDocumentsDirectory();
      if (dir == null) {
        _showSnack(context, "Gagal mendapatkan direktori penyimpanan");
        return;
      }

      final path = "${dir.path}/$filename";

      final response = await Dio().download(finalUrl, path);
      final status = response.statusCode ?? 0;
      if (status == 200 || status == 0) {
        _showSnack(context, "Berhasil diunduh ke: $path");
      } else {
        _showSnack(
            context, "Gagal download. Status code: ${response.statusCode}");
      }
    } catch (e, st) {
      _showSnack(context, "Gagal mengunduh gambar: $e");
      debugPrint("DownloadHelper error: $e\n$st");
    }
  }

  static bool _looksLikeUrl(String s) {
    return s.startsWith('http://') || s.startsWith('https://');
  }

  static void _downloadForWeb(String url, String filename) {
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..click();
    // revoke not strictly needed for one-off download
  }

  static void _showSnack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
