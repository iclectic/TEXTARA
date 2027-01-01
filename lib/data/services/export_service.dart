import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sqflite/sqflite.dart';
import 'package:textara/core/constants/app_constants.dart';
import 'package:textara/data/database/annotation_dao.dart';
import 'package:textara/data/database/book_dao.dart';
import 'package:textara/data/database/collection_dao.dart';
import 'package:textara/data/database/database_helper.dart';
import 'package:textara/data/database/idea_thread_dao.dart';
import 'package:textara/data/services/encrypted_backup.dart';
import 'package:textara/data/services/file_storage_service.dart';
import 'package:textara/data/services/import_security_policy.dart';
import 'package:textara/domain/entities/backup_data.dart';
import 'package:textara/domain/entities/idea_thread.dart';

class ExportService {
  final BookDao _bookDao;
  final AnnotationDao _annotationDao;
  final CollectionDao _collectionDao;
  final IdeaThreadDao _ideaThreadDao;
  final FileStorageService _fileStorage;
  final ImportSecurityPolicy _securityPolicy;

  ExportService(
    this._bookDao,
    this._annotationDao,
    this._collectionDao,
    this._ideaThreadDao,
    this._fileStorage, [
    ImportSecurityPolicy? securityPolicy,
  ]) : _securityPolicy = securityPolicy ?? ImportSecurityPolicy();

  factory ExportService.create() {
    final dbHelper = DatabaseHelper();
    return ExportService(
      BookDao(dbHelper),
      AnnotationDao(dbHelper),
      CollectionDao(dbHelper),
      IdeaThreadDao(dbHelper),
      FileStorageService(),
    );
  }

  Future<String> exportBackup() async {
    final books = await _bookDao.getAllBooks();
    final highlights = await _annotationDao.getAllHighlights();
    final bookmarks = await _annotationDao.getAllBookmarks();
    final collections = await _collectionDao.getAllCollections();
    final ideaThreads = await _ideaThreadDao.getAllThreads();
    final threadHighlightLinks = await _ideaThreadDao.getAllHighlightLinks();

    final backup = BackupData(
      version: AppConstants.appVersion,
      exportedAt: DateTime.now(),
      books: books,
      highlights: highlights,
      bookmarks: bookmarks,
      collections: collections,
      ideaThreads: ideaThreads,
      threadHighlightLinks: threadHighlightLinks,
    );

    final jsonString = const JsonEncoder.withIndent(
      '  ',
    ).convert(backup.toJson());
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final fileName = 'textara_backup_$timestamp.json';
    final exportPath = await _fileStorage.getExportPath(fileName);
    final file = File(exportPath);
    await file.writeAsString(jsonString);
    return exportPath;
  }

  /// Restores a backup in a single SQLite transaction (all-or-nothing).
  ///
  /// Returns `null` when validation fails or the transaction rolls back.
  Future<BackupData?> importBackup(
    String filePath, {
    String? passphrase,
  }) async {
    try {
      final validation = await _securityPolicy.validateBackupFile(filePath);
      if (!validation.isValid) return null;

      final file = File(filePath);
      var jsonString = await file.readAsString();
      final decoded = jsonDecode(jsonString);
      if (decoded is Map<String, dynamic> &&
          decoded['magic'] == EncryptedBackup.magic) {
        if (passphrase == null || passphrase.trim().length < 8) return null;
        jsonString = EncryptedBackup.open(jsonString, passphrase);
      }
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      if (json['books'] is! List || json['version'] is! String) return null;
      final backup = BackupData.fromJson(json);

      if (!backup.isValid) return null;

      final docs = await getApplicationDocumentsDirectory();
      Future<bool> safe(
        String path,
        String folder,
        Set<String> extensions,
      ) async {
        final root = p.join(docs.path, folder);
        return p.dirname(path) == root &&
            p.normalize(path) == path &&
            extensions.contains(p.extension(path).toLowerCase()) &&
            !await Link(root).exists() &&
            !await Link(path).exists();
      }

      final collections = backup.collections.map((c) => c.id).toSet();
      if (collections.length != backup.collections.length ||
          collections.any((id) => id.trim().isEmpty || id.contains(','))) {
        return null;
      }
      for (final book in backup.books) {
        if (!await safe(book.filePath, 'books', {'.${book.format.name}'}) ||
            (book.coverPath != null &&
                !await safe(book.coverPath!, 'covers', {
                  '.jpg',
                  '.jpeg',
                  '.png',
                })) ||
            !collections.containsAll(book.collectionIds)) {
          return null;
        }
      }

      final db = await DatabaseHelper().database;
      await db.transaction((txn) async {
        // REPLACE deletes parents and cascades to unrelated local data.
        Future<void> merge(String table, Map<String, dynamic> row) async {
          if (await txn.update(
                table,
                row,
                where: 'id=?',
                whereArgs: [row['id']],
              ) ==
              0) {
            await txn.insert(table, row);
          }
        }

        for (final collection in backup.collections) {
          await merge(
            'collections',
            _collectionDao.toMapForTransaction(collection),
          );
        }
        for (final book in backup.books) {
          // Metadata backups contain no files. A newer local copy wins.
          final row = _bookDao.toMapForTransaction(book);
          final metadata = Map<String, dynamic>.of(row)
            ..removeWhere(
              (key, _) => const {
                'file_path',
                'cover_path',
                'format',
                'file_size_bytes',
              }.contains(key),
            );
          if (await txn.update(
                'books',
                metadata,
                where: 'id=?',
                whereArgs: [book.id],
              ) ==
              0) {
            await txn.insert('books', row);
          }
          for (final id in book.collectionIds) {
            await txn.insert('book_collections', {
              'book_id': book.id,
              'collection_id': id,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
        for (final highlight in backup.highlights) {
          await merge(
            'highlights',
            _annotationDao.highlightToMapForTransaction(highlight),
          );
        }
        for (final bookmark in backup.bookmarks) {
          await merge(
            'bookmarks',
            _annotationDao.bookmarkToMapForTransaction(bookmark),
          );
        }
        for (final thread in backup.ideaThreads) {
          await merge(
            'idea_threads',
            _ideaThreadDao.toMapForTransaction(thread),
          );
        }
        for (final link in backup.threadHighlightLinks) {
          await txn.insert(
            'thread_highlights',
            _ideaThreadDao.linkToMapForTransaction(link),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });

      return backup;
    } catch (e) {
      return null;
    }
  }

  Future<String> exportHighlightsToMarkdown(
    String bookId,
    String bookTitle,
  ) async {
    final highlights = await _annotationDao.getHighlightsForBook(bookId);
    final buffer = StringBuffer();
    buffer.writeln('# Highlights and Notes');
    buffer.writeln('## ${_securityPolicy.sanitizeExportText(bookTitle)}');
    buffer.writeln();
    buffer.writeln('Exported from Textara on ${DateTime.now().toLocal()}');
    buffer.writeln();

    for (final h in highlights) {
      buffer.writeln('---');
      buffer.writeln();
      buffer.writeln('> ${_securityPolicy.sanitizeExportText(h.selectedText)}');
      buffer.writeln();
      if (h.hasNote) {
        buffer.writeln(
          '**Note:** ${_securityPolicy.sanitizeExportText(h.note!)}',
        );
        buffer.writeln();
      }
      buffer.writeln(
        '*Highlighted on ${h.createdAt.toLocal().toString().split('.').first}*',
      );
      buffer.writeln();
    }

    final fileName =
        '${bookTitle.replaceAll(RegExp(r'[^\w\s]'), '')}_highlights.md';
    final exportPath = await _fileStorage.getExportPath(fileName);
    final file = File(exportPath);
    await file.writeAsString(buffer.toString());
    return exportPath;
  }

  Future<String> exportThreadToMarkdown(IdeaThread thread) async {
    final evidence = await _ideaThreadDao.getEvidenceForThread(thread.id);
    final buffer = StringBuffer()
      ..writeln('# ${_securityPolicy.sanitizeExportText(thread.title)}')
      ..writeln();
    if (thread.description?.trim().isNotEmpty == true) {
      buffer
        ..writeln(_securityPolicy.sanitizeExportText(thread.description!))
        ..writeln();
    }
    if (thread.synthesisNote?.trim().isNotEmpty == true) {
      buffer
        ..writeln('## Synthesis')
        ..writeln()
        ..writeln(_securityPolicy.sanitizeExportText(thread.synthesisNote!))
        ..writeln();
    }
    buffer
      ..writeln('## Evidence')
      ..writeln();
    for (final item in evidence) {
      buffer
        ..writeln('### ${_securityPolicy.sanitizeExportText(item.bookTitle)}')
        ..writeln();
      if (item.highlight.chapterId?.isNotEmpty == true) {
        buffer
          ..writeln(
            '*${_securityPolicy.sanitizeExportText(item.highlight.chapterId!)}*',
          )
          ..writeln();
      }
      buffer
        ..writeln(
          '> ${_securityPolicy.sanitizeExportText(item.highlight.selectedText)}',
        )
        ..writeln();
      if (item.highlight.hasNote) {
        buffer
          ..writeln(
            '**Reading note:** ${_securityPolicy.sanitizeExportText(item.highlight.note!)}',
          )
          ..writeln();
      }
      if (item.hasReflection) {
        buffer
          ..writeln(
            '**Thread reflection:** ${_securityPolicy.sanitizeExportText(item.reflection!)}',
          )
          ..writeln();
      }
    }
    buffer.writeln('*Exported from Textara on ${DateTime.now().toLocal()}*');
    final safeTitle = thread.title.replaceAll(RegExp(r'[^\w\s]'), '');
    final exportPath = await _fileStorage.getExportPath(
      '${safeTitle}_thread.md',
    );
    await File(exportPath).writeAsString(buffer.toString());
    return exportPath;
  }

  Future<String> exportHighlightsToPdf(String bookId, String bookTitle) async {
    final highlights = await _annotationDao.getHighlightsForBook(bookId);

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) {
          final widgets = <pw.Widget>[
            pw.Header(
              level: 0,
              child: pw.Text(
                'Highlights and Notes',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Text(bookTitle, style: const pw.TextStyle(fontSize: 18)),
            pw.SizedBox(height: 8),
            pw.Text(
              'Exported from Textara on ${DateTime.now().toLocal().toString().split('.').first}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 20),
          ];

          for (final h in highlights) {
            widgets.add(pw.Divider());
            widgets.add(pw.SizedBox(height: 8));
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    left: pw.BorderSide(color: PdfColors.amber, width: 3),
                  ),
                ),
                child: pw.Text(
                  h.selectedText,
                  style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
                ),
              ),
            );
            if (h.hasNote) {
              widgets.add(pw.SizedBox(height: 4));
              widgets.add(
                pw.Text(
                  'Note: ${h.note}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              );
            }
            widgets.add(pw.SizedBox(height: 8));
          }

          return widgets;
        },
      ),
    );

    final fileName =
        '${bookTitle.replaceAll(RegExp(r'[^\w\s]'), '')}_highlights.pdf';
    final exportPath = await _fileStorage.getExportPath(fileName);
    final file = File(exportPath);
    await file.writeAsBytes(await pdf.save());
    return exportPath;
  }
}
