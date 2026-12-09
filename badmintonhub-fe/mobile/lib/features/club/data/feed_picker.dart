// Photo library access for Tạo bài / avatar (image_picker, works on web too). Tests override [feedImagePickerProvider].
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/feed_media_rules.dart';

typedef ImagePick = Future<List<RawPick>> Function({required int limit});

Future<List<RawPick>> _pick({required int limit}) async {
  if (limit <= 0) return const [];
  final picker = ImagePicker();
  final files = limit == 1 ? [?await picker.pickImage(source: ImageSource.gallery)] : await picker.pickMultiImage(limit: limit);
  return [for (final f in files) RawPick(name: f.name, mime: f.mimeType, bytes: await f.readAsBytes())];
}

final feedImagePickerProvider = Provider<ImagePick>((_) => _pick);
