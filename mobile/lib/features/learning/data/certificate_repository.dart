import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/api/api_exception.dart';

/// Certificate PDFs (PRD-06 FR-10): rendered by the API in the account's language and kept in app-private
/// storage next to the stamped documents (so they go when the account's documents are deleted), one file per
/// certificate. Opens offline once fetched; "download again" picks up a language change.
class CertificateRepository {
  CertificateRepository({required this.api, required this.root});

  final Dio api;

  /// The documents folder: `<root>/<userId>/certificates/<id>.pdf`.
  final Directory root;

  static final _id = RegExp(r'^[0-9A-Za-z]{10,40}$');

  Directory folderFor(String userId) {
    if (!_id.hasMatch(userId)) throw ArgumentError('bad id');
    final sep = Platform.pathSeparator;
    return Directory('${root.path}$sep$userId${sep}certificates');
  }

  File fileFor(String userId, String certificateId) {
    if (!_id.hasMatch(certificateId)) throw ArgumentError('bad id');
    return File('${folderFor(userId).path}${Platform.pathSeparator}$certificateId.pdf');
  }

  Future<File?> saved(String userId, String certificateId) async {
    final file = fileFor(userId, certificateId);
    return await file.exists() ? file : null;
  }

  /// Downloads the PDF (our headers: the API checks it is mine and still valid). A certificate the API no
  /// longer hands out (revoked, gone) loses its saved copy.
  Future<File> fetch(String userId, String certificateId) async {
    final target = fileFor(userId, certificateId);
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    try {
      await ApiException.guard(
        () => api.download(
          '/me/certificates/$certificateId/pdf',
          part.path,
          options: Options(headers: {'Accept': 'application/pdf'}),
        ),
      );
      await part.rename(target.path);
      return target;
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 410) await forget(userId, certificateId);
      rethrow;
    } finally {
      if (await part.exists()) await part.delete();
    }
  }

  Future<void> forget(String userId, String certificateId) async {
    final file = fileFor(userId, certificateId);
    if (await file.exists()) await file.delete();
  }

  /// Keeps only the saved copies of [validIds] (the API's current list): revoked or vanished certificates,
  /// which carry the student's name, don't stay on the phone.
  Future<void> keepOnly(String userId, Set<String> validIds) async {
    final folder = folderFor(userId);
    if (!await folder.exists()) return;
    await for (final entry in folder.list()) {
      final name = entry.uri.pathSegments.last;
      final id = name.endsWith('.pdf') ? name.substring(0, name.length - 4) : null;
      if (entry is File && (id == null || !validIds.contains(id))) await entry.delete();
    }
  }
}
