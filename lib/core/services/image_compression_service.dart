import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Compresses product and profile photos on-device before upload so
/// sellers on slow Ethiopian mobile connections experience fast uploads.
class ImageCompressionService {
  static const _uuid = Uuid();

  Future<File> compressImage(
    File input, {
    int maxDimension = 1440,
    int quality = 78,
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final targetPath = p.join(
        tempDir.path,
        'shiromeda_${_uuid.v4()}.jpg',
      );
      final compressed = await FlutterImageCompress.compressAndGetFile(
        input.absolute.path,
        targetPath,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality,
        format: CompressFormat.jpeg,
      );
      if (compressed != null) {
        return File(compressed.path);
      }
    } catch (_) {
      // Fallback to original file if platform compressor is unavailable
    }
    return input;
  }

  Future<List<File>> compressMany(List<File> files) async {
    return Future.wait(files.map(compressImage));
  }
}
