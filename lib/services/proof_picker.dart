import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../models.dart';
import '../utils/format.dart';

class PickedProof {
  const PickedProof({
    required this.bytes,
    required this.mime,
    required this.extension,
  });

  final Uint8List bytes;
  final String mime;
  final String extension;
}

/// انتخاب عکس مدرک؛ در تست‌ها با یک پیاده‌سازی ساختگی جای آن می‌نشیند.
abstract class ProofPicker {
  /// اگر کاربر انتخاب را لغو کند null برمی‌گرداند.
  Future<PickedProof?> pick();
}

class GalleryProofPicker implements ProofPicker {
  GalleryProofPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedProof?> pick() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 82,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > AppConfig.maxUploadBytes) {
      throw const AppException(
        'حجم عکس بیشتر از ۳ مگابایت است. عکس دیگری انتخاب کنید.',
      );
    }
    final kind = detectImageKind(bytes);
    if (kind == null) {
      throw const AppException('فقط عکس JPG یا PNG مجاز است.');
    }
    return PickedProof(
      bytes: bytes,
      mime: kind.mime,
      extension: kind.extension,
    );
  }
}
