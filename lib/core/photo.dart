import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

/// Camera or gallery, as a JPEG at most [size] px on its longer side. Null when cancelled.
/// Shared by Log food (1280) and the avatar (512, D-086).
Future<Uint8List?> pickAndCompress({required bool camera, int size = 1280}) async {
  final f = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: size.toDouble(),
    maxHeight: size.toDouble(),
    imageQuality: 80,
  );
  if (f == null) return null;
  // image_picker keeps PNG as PNG; the buckets and the AI function only take JPEG.
  return FlutterImageCompress.compressWithFile(f.path, minWidth: size, minHeight: size, quality: 80, format: CompressFormat.jpeg);
}
