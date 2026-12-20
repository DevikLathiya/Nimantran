import 'dart:io';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';

class ExcelService {
  static const _uuid = Uuid();

  /// Exports ONLY `Name` and `Mobile` for sharing with close relatives.
  static Future<File> exportContactsOnly({
    required String eventName,
    required List<Guest> guests,
  }) async {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Contacts';
    final sheet = excel[sheetName];

    sheet.appendRow([
      TextCellValue('Name'),
      TextCellValue('Mobile'),
    ]);

    for (final g in guests) {
      sheet.appendRow([
        TextCellValue(g.name),
        TextCellValue(g.mobile),
      ]);
    }

    return _saveExcelFile(excel, '${_slug(eventName)}_contacts.xlsx');
  }

  /// Exports full backup with all columns.
  static Future<File> exportFullBackup({
    required String eventName,
    required List<Guest> guests,
  }) async {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Guests';
    final sheet = excel[sheetName];

    sheet.appendRow([
      TextCellValue('Name'),
      TextCellValue('Mobile'),
      TextCellValue('Category'),
      TextCellValue('Main_Card'),
      TextCellValue('Card_2'),
      TextCellValue('File_Sent'),
      TextCellValue('Call_Done'),
      TextCellValue('Note'),
    ]);

    for (final g in guests) {
      sheet.appendRow([
        TextCellValue(g.name),
        TextCellValue(g.mobile),
        TextCellValue(g.category ?? ''),
        TextCellValue(g.mainCard.label),
        TextCellValue(g.card2.label),
        TextCellValue(g.fileSent ? 'Yes' : 'No'),
        TextCellValue(g.callDone ? 'Yes' : 'No'),
        TextCellValue(g.note ?? ''),
      ]);
    }

    return _saveExcelFile(excel, '${_slug(eventName)}_backup.xlsx');
  }

  /// Picks an `.xlsx` file and parses both 2-column (`Name`, `Mobile`)
  /// and full-backup formats cleanly.
  static Future<List<Guest>?> pickAndParseExcel() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (files.isEmpty || files.single.path == null) {
      return null;
    }

    final bytes = await File(files.single.path!).readAsBytes();
    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) return [];

    final sheet = excel.tables.values.first;
    if (sheet.rows.isEmpty) return [];

    final headerRow = sheet.rows.first
        .map((c) => (c?.value?.toString() ?? '').trim().toLowerCase())
        .toList();

    int colIndex(List<String> aliases, {int fallback = -1}) {
      for (int i = 0; i < headerRow.length; i++) {
        final h = headerRow[i];
        if (aliases.any((a) => h == a || h.contains(a))) return i;
      }
      return fallback;
    }

    final nameIdx = colIndex(['name', 'guest'], fallback: 0);
    final mobileIdx = colIndex(['mobile', 'phone', 'number', 'contact'], fallback: 1);
    final catIdx = colIndex(['category', 'group', 'type', 'relation']);
    final mainIdx = colIndex(['main_card', 'main card', 'main']);
    final card2Idx = colIndex(['card_2', 'card 2', 'second_card', 'second card']);
    final fileSentIdx = colIndex(['file_sent', 'file sent', 'sent']);
    final callDoneIdx = colIndex(['call_done', 'call done', 'call']);
    final noteIdx = colIndex(['note', 'remark']);

    String cellAt(List<Data?> row, int idx) {
      if (idx < 0 || idx >= row.length) return '';
      return (row[idx]?.value?.toString() ?? '').trim();
    }

    bool parseBool(String value) {
      final v = value.trim().toLowerCase();
      return v == 'yes' || v == 'true' || v == '1' || v == 'sent' || v == 'done';
    }

    final guests = <Guest>[];
    for (int r = 1; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      final name = cellAt(row, nameIdx);
      final rawMobile = cellAt(row, mobileIdx);
      final mobile = Guest.normalizeMobile(rawMobile);
      if (name.isEmpty && mobile.isEmpty) continue;

      final cat = cellAt(row, catIdx);
      final note = cellAt(row, noteIdx);

      guests.add(
        Guest(
          id: _uuid.v4(),
          name: name.isEmpty ? mobile : name,
          mobile: mobile.isEmpty ? rawMobile : mobile,
          category: cat.isEmpty ? null : cat,
          mainCard: CardType.fromString(cellAt(row, mainIdx)),
          card2: CardType.fromString(cellAt(row, card2Idx)),
          fileSent: parseBool(cellAt(row, fileSentIdx)),
          callDone: parseBool(cellAt(row, callDoneIdx)),
          note: note.isEmpty ? null : note,
        ),
      );
    }

    return guests;
  }

  static Future<File> _saveExcelFile(Excel excel, String fileName) async {
    final bytes = excel.encode();
    if (bytes == null) {
      throw Exception('Failed to generate Excel file.');
    }
    final docs = await getApplicationDocumentsDirectory();
    final exportsDir = Directory(p.join(docs.path, 'exports'));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    final file = File(p.join(exportsDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static String _slug(String input) {
    final cleaned = input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return cleaned.replaceAll(RegExp(r'^_+|_+$'), '');
  }
}
