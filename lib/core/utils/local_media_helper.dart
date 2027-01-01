import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import '../services/image_compression_service.dart';

/// Cross-platform registry and preview/upload helper for user-picked media.
/// Stores in-memory bytes on Web (`blob:` URLs) while transparently supporting
/// native `dart:io` [File] compression and uploads on Android & iOS.
abstract final class LocalMediaHelper {
  static final Map<String, Uint8List> _bytesByPath = {};
  static final Map<String, String> _namesByPath = {};

  static Future<void> registerXFile(XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) {
        _bytesByPath[file.path] = bytes;
        final name = file.name.isNotEmpty ? file.name : p.basename(file.path);
        if (name.isNotEmpty) {
          _namesByPath[file.path] = name;
        }
      }
    } catch (_) {}
  }

  static Future<void> registerXFiles(Iterable<XFile> files) async {
    for (final f in files) {
      await registerXFile(f);
    }
  }

  static void registerBytes(
    String pathKey,
    Uint8List bytes, {
    String? fileName,
  }) {
    if (bytes.isEmpty) return;
    _bytesByPath[pathKey] = bytes;
    if (fileName != null && fileName.isNotEmpty) {
      _namesByPath[pathKey] = fileName;
    }
  }

  static Uint8List? bytesFor(String path) => _bytesByPath[path];

  static bool existsSync(String path) {
    if (_bytesByPath.containsKey(path)) return true;
    if (kIsWeb) return false;
    try {
      return File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  static Future<int> length(File file) async {
    final cached = _bytesByPath[file.path];
    if (cached != null) return cached.length;
    if (kIsWeb) return 0;
    try {
      return await file.length();
    } catch (_) {
      return 0;
    }
  }

  static String fileNameFor(String path, {String fallback = 'upload.jpg'}) {
    final cachedName = _namesByPath[path];
    if (cachedName != null && cachedName.isNotEmpty) return cachedName;
    final base = p.basename(path);
    if (base.isNotEmpty && !base.startsWith('blob:')) return base;
    return fallback;
  }

  static ImageProvider imageProvider(File file) {
    final bytes = _bytesByPath[file.path];
    if (bytes != null) {
      return MemoryImage(bytes);
    }
    if (kIsWeb) {
      return NetworkImage(file.path);
    }
    return FileImage(file);
  }

  static Widget imagePreview(
    String path, {
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
  }) {
    final bytes = _bytesByPath[path];
    if (bytes != null) {
      return Image.memory(bytes, fit: fit, width: width, height: height);
    }
    if (kIsWeb) {
      return Image.network(path, fit: fit, width: width, height: height);
    }
    return Image.file(File(path), fit: fit, width: width, height: height);
  }

  static Future<MultipartFile> toMultipartFile(
    File file, {
    ImageCompressionService? imageService,
    bool isImage = true,
    int maxDimension = 1440,
    int quality = 80,
    String fallbackName = 'upload.jpg',
  }) async {
    final cachedBytes = _bytesByPath[file.path];
    final filename = fileNameFor(file.path, fallback: fallbackName);

    if (kIsWeb) {
      if (cachedBytes != null) {
        return MultipartFile.fromBytes(cachedBytes, filename: filename);
      }
      throw StateError('Image bytes unavailable on Web for ${file.path}');
    }

    var target = file;
    if (isImage && imageService != null) {
      target = await imageService.compressImage(
        file,
        maxDimension: maxDimension,
        quality: quality,
      );
    }

    if (await target.exists()) {
      return MultipartFile.fromFile(target.path, filename: filename);
    }
    if (cachedBytes != null) {
      return MultipartFile.fromBytes(cachedBytes, filename: filename);
    }
    return MultipartFile.fromFile(file.path, filename: filename);
  }
}
