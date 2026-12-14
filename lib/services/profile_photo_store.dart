import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class ProfilePhotoStore {
  const ProfilePhotoStore();

  Future<File> _file(String id) async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/profile-photo-$id.png');
  }

  Future<String> save(Uint8List photo) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final file = await _file(id);
    try {
      await file.writeAsBytes(photo, flush: true);
      return id;
    } on FileSystemException {
      await remove(id);
      rethrow;
    }
  }

  Future<Uint8List?> read(String id) async {
    if (!RegExp(r'^[0-9]+$').hasMatch(id)) return null;
    final file = await _file(id);
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<void> remove(String id) async {
    if (!RegExp(r'^[0-9]+$').hasMatch(id)) return;
    final file = await _file(id);
    if (await file.exists()) await file.delete();
  }
}
