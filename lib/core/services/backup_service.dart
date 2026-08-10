import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '../local/hive_boxes.dart';
import '../local/hive_database.dart';

/// One backup file shown in the Backup list.
class BackupFileInfo {
  const BackupFileInfo({
    required this.fileName,
    required this.path,
    required this.createdAt,
    required this.sizeBytes,
  });

  final String fileName;
  final String path;
  final DateTime createdAt;
  final int sizeBytes;

  String get sizeLabel {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Creates, lists, restores and deletes local Hive backups.
class BackupService {
  BackupService._();

  static const String _folderName = 'parkpass_backups';
  static const int _formatVersion = 1;

  static const List<String> _boxNames = <String>[
    HiveBoxes.orders,
    HiveBoxes.bookings,
    HiveBoxes.rides,
    HiveBoxes.closings,
    HiveBoxes.reports,
    HiveBoxes.foodMenu,
    HiveBoxes.users,
    HiveBoxes.settings,
    HiveBoxes.syncOutbox,
    HiveBoxes.meta,
    HiveBoxes.branches,
    HiveBoxes.items,
  ];

  static Future<Directory> backupsDirectory() async {
    final Directory base = await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}${Platform.pathSeparator}$_folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<List<BackupFileInfo>> listBackups() async {
    final Directory dir = await backupsDirectory();
    final List<FileSystemEntity> entities = await dir.list().toList();
    final List<BackupFileInfo> result = <BackupFileInfo>[];

    for (final FileSystemEntity entity in entities) {
      if (entity is! File) continue;
      final String name = entity.uri.pathSegments.isEmpty
          ? entity.path
          : entity.uri.pathSegments.last;
      if (!name.toLowerCase().endsWith('.json')) continue;
      final FileStat stat = await entity.stat();
      result.add(
        BackupFileInfo(
          fileName: name,
          path: entity.path,
          createdAt: stat.modified,
          sizeBytes: stat.size,
        ),
      );
    }

    result.sort(
      (BackupFileInfo a, BackupFileInfo b) =>
          b.createdAt.compareTo(a.createdAt),
    );
    return result;
  }

  static Future<BackupFileInfo> createBackup({
    String operatorName = '',
    bool alsoDownload = true,
  }) async {
    if (!HiveDatabase.isReady) {
      throw Exception('Local database is not ready.');
    }

    final DateTime now = DateTime.now();
    final Map<String, dynamic> boxes = <String, dynamic>{};
    for (final String name in _boxNames) {
      final Box<dynamic> box = HiveDatabase.box(name);
      final Map<String, dynamic> entries = <String, dynamic>{};
      for (final dynamic key in box.keys) {
        entries[key.toString()] = _jsonSafe(box.get(key));
      }
      boxes[name] = entries;
    }

    final Map<String, dynamic> payload = <String, dynamic>{
      'version': _formatVersion,
      'app': 'parkpass',
      'createdAt': now.toIso8601String(),
      'createdBy': operatorName,
      'boxes': boxes,
    };

    final String json = const JsonEncoder.withIndent('  ').convert(payload);
    final Uint8List bytes = Uint8List.fromList(utf8.encode(json));

    final String stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final String fileName = 'parkpass_backup_$stamp.json';

    final Directory dir = await backupsDirectory();
    final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);

    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      await meta.put('last_backup_at', now.toIso8601String());
      await meta.put('last_backup_file', fileName);
    } catch (error) {
      debugPrint('BackupService meta update failed: $error');
    }

    if (alsoDownload) {
      try {
        await FileSaver.instance.saveFile(
          name: fileName.replaceAll('.json', ''),
          bytes: bytes,
          ext: 'json',
          mimeType: MimeType.text,
        );
      } catch (error) {
        debugPrint('BackupService download failed: $error');
      }
    }

    final FileStat stat = await file.stat();
    return BackupFileInfo(
      fileName: fileName,
      path: file.path,
      createdAt: stat.modified,
      sizeBytes: stat.size,
    );
  }

  static Future<void> restoreBackup(String path) async {
    if (!HiveDatabase.isReady) {
      throw Exception('Local database is not ready.');
    }

    final File file = File(path);
    if (!await file.exists()) {
      throw Exception('Backup file not found.');
    }

    final String raw = await file.readAsString();
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw Exception('Invalid backup file.');
    }
    final Map<String, dynamic> payload = Map<String, dynamic>.from(decoded);
    if ((payload['app'] ?? '').toString() != 'parkpass') {
      throw Exception('This file is not a ParkPass backup.');
    }
    final Object? boxesRaw = payload['boxes'];
    if (boxesRaw is! Map) {
      throw Exception('Backup has no data boxes.');
    }
    final Map<String, dynamic> boxes = Map<String, dynamic>.from(boxesRaw);

    for (final String name in _boxNames) {
      final Box<dynamic> box = HiveDatabase.box(name);
      await box.clear();
      final Object? entriesRaw = boxes[name];
      if (entriesRaw is! Map) continue;
      for (final MapEntry<dynamic, dynamic> entry
          in Map<dynamic, dynamic>.from(entriesRaw).entries) {
        await box.put(entry.key.toString(), entry.value);
      }
    }

    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      await meta.put('last_restore_at', DateTime.now().toIso8601String());
      await meta.put(
        'last_restore_file',
        file.uri.pathSegments.isEmpty
            ? file.path
            : file.uri.pathSegments.last,
      );
    } catch (_) {}
  }

  static Future<void> deleteBackup(String path) async {
    final File file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  static DateTime? lastBackupAt() {
    try {
      final dynamic raw =
          HiveDatabase.box(HiveBoxes.meta).get('last_backup_at');
      return DateTime.tryParse((raw ?? '').toString());
    } catch (_) {
      return null;
    }
  }

  static Object? _jsonSafe(Object? value) {
    if (value == null || value is num || value is String || value is bool) {
      return value;
    }
    if (value is Map) {
      return value.map(
        (dynamic k, dynamic v) => MapEntry(k.toString(), _jsonSafe(v)),
      );
    }
    if (value is List) {
      return value.map(_jsonSafe).toList();
    }
    return value.toString();
  }
}
