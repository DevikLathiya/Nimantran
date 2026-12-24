import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';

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

  /// Exports full backup with dynamic columns matching [cardGroups].
  static Future<File> exportFullBackup({
    required String eventName,
    required List<Guest> guests,
    List<CardGroupConfig>? cardGroups,
  }) async {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Guests';
    final sheet = excel[sheetName];
    final groups = (cardGroups ?? legacyDefaultCardGroups())
        .where((g) => !g.isSingleCard)
        .toList();

    sheet.appendRow([
      TextCellValue('Name'),
      TextCellValue('Mobile'),
      TextCellValue('Category'),
      for (final g in groups) TextCellValue(g.name),
      TextCellValue('File_Sent'),
      TextCellValue('Call_Done'),
      TextCellValue('Note'),
    ]);

    for (final guest in guests) {
      sheet.appendRow([
        TextCellValue(guest.name),
        TextCellValue(guest.mobile),
        TextCellValue(guest.category ?? ''),
        for (final g in groups)
          TextCellValue(
            g.optionById(guest.optionIdForGroup(g.id))?.label ?? 'None',
          ),
        TextCellValue(guest.fileSent ? 'Yes' : 'No'),
        TextCellValue(guest.callDone ? 'Yes' : 'No'),
        TextCellValue(guest.note ?? ''),
      ]);
    }

    return _saveExcelFile(excel, '${_slug(eventName)}_backup.xlsx');
  }

  /// Picks an `.xlsx` file and returns all non-empty sheets with parsed guests.
  /// Supports multi-sheet workbooks, blank leading rows, numeric phone cells,
  /// 2-column (`Name`, `Mobile`), and full-backup formats.
  static Future<List<({String sheetName, List<Guest> guests})>?>
      pickAndParseExcelSheets({
    List<CardGroupConfig>? cardGroups,
    void Function()? onFilePicked,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (files.isEmpty || files.single.path == null) {
      return null;
    }

    onFilePicked?.call();
    // Yield a frame so any loading dialog can render before background decoding.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final path = files.single.path!;
    final groups = cardGroups;
    return Isolate.run(() async {
      final bytes = await File(path).readAsBytes();
      return parseExcelBytes(bytes, cardGroups: groups);
    });
  }

  /// Parses `.xlsx` bytes directly from the ZIP/XML structure (fast, low-memory,
  /// immune to `numFmtId` and style-table crashes).
  static List<({String sheetName, List<Guest> guests})> parseExcelBytes(
    Uint8List bytes, {
    List<CardGroupConfig>? cardGroups,
  }) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final filesByPath = <String, ArchiveFile>{};
    for (final f in archive.files) {
      if (f.isFile) {
        filesByPath[f.name.replaceAll('\\', '/')] = f;
      }
    }

    String? readXmlString(String path) {
      final normalized = path.startsWith('/') ? path.substring(1) : path;
      final file = filesByPath[normalized] ??
          filesByPath[normalized.toLowerCase()];
      if (file == null) return null;
      return utf8.decode(file.content as List<int>, allowMalformed: true);
    }

    // 1. Shared strings table
    final sharedStrings = <String>[];
    final sstXml = readXmlString('xl/sharedStrings.xml');
    if (sstXml != null) {
      final sstDoc = XmlDocument.parse(sstXml);
      for (final si in sstDoc.findAllElements('si')) {
        final buf = StringBuffer();
        for (final t in si.findAllElements('t')) {
          buf.write(t.innerText);
        }
        sharedStrings.add(buf.toString());
      }
    }

    // 2. Map rId -> worksheet path from xl/_rels/workbook.xml.rels
    final relTargets = <String, String>{};
    final relsXml = readXmlString('xl/_rels/workbook.xml.rels');
    if (relsXml != null) {
      final relsDoc = XmlDocument.parse(relsXml);
      for (final rel in relsDoc.findAllElements('Relationship')) {
        final id = rel.getAttribute('Id');
        final target = rel.getAttribute('Target');
        if (id != null && target != null) {
          final clean = target.startsWith('/')
              ? target.substring(1)
              : (target.startsWith('xl/') ? target : 'xl/$target');
          relTargets[id] = clean;
        }
      }
    }

    // 3. Ordered sheets from xl/workbook.xml
    final sheetEntries = <({String name, String path})>[];
    final wbXml = readXmlString('xl/workbook.xml');
    if (wbXml != null) {
      final wbDoc = XmlDocument.parse(wbXml);
      for (final sheetEl in wbDoc.findAllElements('sheet')) {
        final name = sheetEl.getAttribute('name') ?? 'Sheet';
        final rId = sheetEl.getAttribute('r:id') ??
            sheetEl.attributes
                .where((a) => a.name.local == 'id')
                .map((a) => a.value)
                .firstOrNull;
        final target = rId != null ? relTargets[rId] : null;
        if (target != null) {
          sheetEntries.add((name: name, path: target));
        }
      }
    }

    // Fallback if workbook.xml didn't list relationships cleanly
    if (sheetEntries.isEmpty) {
      final sheetPaths = filesByPath.keys
          .where((k) => k.startsWith('xl/worksheets/sheet') && k.endsWith('.xml'))
          .toList()
        ..sort();
      for (int i = 0; i < sheetPaths.length; i++) {
        sheetEntries.add((name: 'Sheet ${i + 1}', path: sheetPaths[i]));
      }
    }

    final results = <({String sheetName, List<Guest> guests})>[];
    for (final entry in sheetEntries) {
      final sheetXml = readXmlString(entry.path);
      if (sheetXml == null) continue;
      final rows = _extractRowsFromSheetXml(sheetXml, sharedStrings);
      final parsed = _parseRows(rows, cardGroups: cardGroups);
      if (parsed.isNotEmpty) {
        results.add((sheetName: entry.name, guests: parsed));
      }
    }
    return results;
  }

  static int _colIndexFromRef(String ref) {
    int col = 0;
    for (int i = 0; i < ref.length; i++) {
      final code = ref.codeUnitAt(i);
      if (code >= 65 && code <= 90) {
        col = col * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        col = col * 26 + (code - 96);
      } else {
        break;
      }
    }
    return col > 0 ? col - 1 : -1;
  }

  static String _formatNumericString(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final d = double.tryParse(trimmed);
    if (d == null || !d.isFinite) return trimmed;
    if ((d - d.roundToDouble()).abs() < 1e-6) {
      return d.round().toString();
    }
    return trimmed;
  }

  static List<List<String>> _extractRowsFromSheetXml(
    String xmlStr,
    List<String> sharedStrings,
  ) {
    final doc = XmlDocument.parse(xmlStr);
    final rows = <List<String>>[];

    for (final rowEl in doc.findAllElements('row')) {
      final rowCells = <String>[];
      int nextCol = 0;

      for (final cEl in rowEl.findElements('c')) {
        final ref = cEl.getAttribute('r');
        final col = ref != null ? _colIndexFromRef(ref) : nextCol;
        final targetCol = col >= 0 ? col : nextCol;
        nextCol = targetCol + 1;

        // Skip absurdly far-right empty formatting columns (> 50)
        if (targetCol > 50) continue;

        final type = cEl.getAttribute('t');
        String value = '';
        if (type == 'inlineStr') {
          final isEl = cEl.getElement('is');
          if (isEl != null) {
            final buf = StringBuffer();
            for (final t in isEl.findAllElements('t')) {
              buf.write(t.innerText);
            }
            value = buf.toString().trim();
          }
        } else {
          final vText = cEl.getElement('v')?.innerText ?? '';
          if (type == 's') {
            final idx = int.tryParse(vText.trim());
            if (idx != null && idx >= 0 && idx < sharedStrings.length) {
              value = sharedStrings[idx].trim();
            }
          } else if (type == 'str' || type == 'e' || type == 'b') {
            value = vText.trim();
          } else {
            value = _formatNumericString(vText);
          }
        }

        while (rowCells.length <= targetCol) {
          rowCells.add('');
        }
        rowCells[targetCol] = value;
      }

      if (rowCells.any((c) => c.isNotEmpty)) {
        rows.add(rowCells);
      }
    }
    return rows;
  }

  /// Picks an `.xlsx` file and parses the first non-empty sheet.
  static Future<List<Guest>?> pickAndParseExcel({
    List<CardGroupConfig>? cardGroups,
  }) async {
    final sheets = await pickAndParseExcelSheets(cardGroups: cardGroups);
    if (sheets == null) return null;
    if (sheets.isEmpty) return [];
    return sheets.first.guests;
  }

  static List<Guest> _parseRows(
    List<List<String>> rows, {
    List<CardGroupConfig>? cardGroups,
  }) {
    if (rows.isEmpty) return [];

    const nameAliases = ['name', 'guest'];
    const mobileAliases = [
      'mobile',
      'phone',
      'number',
      'contact',
      'mob',
      'whatsapp',
      'tel',
      'cell',
      'm.no',
      'mo.no',
      'ph',
    ];
    const exactMobileAliases = ['mo', 'mo.', 'no', 'no.'];

    bool matchesMobileHeader(String h) {
      if (h.isEmpty) return false;
      if (exactMobileAliases.contains(h)) return true;
      return mobileAliases.any((a) => h == a || h.contains(a));
    }

    // Scan first 15 rows to locate the header row (handles title/blank rows).
    int headerRowIndex = 0;
    for (int r = 0; r < rows.length && r < 15; r++) {
      final cells = rows[r].map((c) => c.trim().toLowerCase()).toList();
      final hasName =
          cells.any((h) => nameAliases.any((a) => h == a || h.contains(a)));
      final hasMobile = cells.any(matchesMobileHeader);
      if (hasName && hasMobile) {
        headerRowIndex = r;
        break;
      }
      if (hasName || hasMobile) {
        headerRowIndex = r;
      }
    }

    final headerRow =
        rows[headerRowIndex].map((c) => c.trim().toLowerCase()).toList();

    int colIndex(List<String> aliases, {int fallback = -1}) {
      for (int i = 0; i < headerRow.length; i++) {
        final h = headerRow[i];
        if (h.isEmpty) continue;
        if (aliases.any((a) => h == a || h.contains(a))) return i;
      }
      return fallback;
    }

    final nameIdx = colIndex(nameAliases, fallback: 0);
    int mobileIdx = -1;
    for (int i = 0; i < headerRow.length; i++) {
      if (matchesMobileHeader(headerRow[i])) {
        mobileIdx = i;
        break;
      }
    }

    // If no mobile header matched (or that column has no phone numbers),
    // auto-detect the column containing 10-digit phone numbers from data rows.
    int countValidPhonesInCol(int col) {
      if (col < 0) return 0;
      int hits = 0;
      int checked = 0;
      for (int r = headerRowIndex + 1; r < rows.length && checked < 30; r++) {
        final row = rows[r];
        if (col >= row.length) continue;
        final txt = row[col].trim();
        if (txt.isEmpty) continue;
        checked++;
        if (Guest.normalizeMobile(txt).length == 10) hits++;
      }
      return hits;
    }

    if (mobileIdx == -1 || countValidPhonesInCol(mobileIdx) == 0) {
      int bestCol = mobileIdx == -1 ? 1 : mobileIdx;
      int bestHits = 0;
      final maxCols = math.min(
        30,
        rows
            .skip(headerRowIndex)
            .take(30)
            .fold<int>(0, (m, r) => r.length > m ? r.length : m),
      );
      for (int c = 0; c < maxCols; c++) {
        if (c == nameIdx) continue;
        final hits = countValidPhonesInCol(c);
        if (hits > bestHits) {
          bestHits = hits;
          bestCol = c;
        }
      }
      mobileIdx = bestCol;
    }
    final catIdx =
        colIndex(['category', 'catagory', 'group', 'type', 'relation']);
    final mainIdx = colIndex(['main_card', 'main card', 'main']);
    final card2Idx = colIndex(['card_2', 'card 2', 'second_card', 'second card']);
    final fileSentIdx = colIndex(['file_sent', 'file sent', 'sent']);
    final callDoneIdx = colIndex(['call_done', 'call done', 'call']);
    final noteIdx = colIndex(['note', 'remark']);

    final groups = cardGroups ?? legacyDefaultCardGroups();
    final groupColIdx = <String, int>{};
    for (final g in groups) {
      final idx = colIndex([g.name.toLowerCase(), g.id.toLowerCase()]);
      if (idx != -1) groupColIdx[g.id] = idx;
    }

    String cellAt(List<String> row, int idx) {
      if (idx < 0 || idx >= row.length) return '';
      return row[idx].trim();
    }

    bool parseBool(String value) {
      final v = value.trim().toLowerCase();
      return v == 'yes' || v == 'true' || v == '1' || v == 'sent' || v == 'done';
    }

    final guests = <Guest>[];
    for (int r = headerRowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      final name = cellAt(row, nameIdx);
      final rawMobile = cellAt(row, mobileIdx);
      final mobile = Guest.normalizeMobile(rawMobile);
      if (name.isEmpty && mobile.isEmpty) continue;

      final cat = cellAt(row, catIdx);
      final note = cellAt(row, noteIdx);
      final assigned = <String, String>{};

      for (final g in groups) {
        final col = groupColIdx[g.id];
        if (col == null) continue;
        final raw = cellAt(row, col).toLowerCase();
        if (raw.isEmpty || raw == 'none') continue;
        for (final opt in g.options) {
          if (opt.label.toLowerCase() == raw ||
              opt.displayShort.toLowerCase() == raw ||
              opt.id.toLowerCase() == raw) {
            assigned[g.id] = opt.id;
            break;
          }
        }
      }

      final mainCard = CardType.fromString(cellAt(row, mainIdx));
      final card2 = CardType.fromString(cellAt(row, card2Idx));
      if (!assigned.containsKey('main') && mainCard != CardType.none) {
        assigned['main'] = mainCard.name;
      }
      if (!assigned.containsKey('card2') && card2 != CardType.none) {
        assigned['card2'] = card2.name;
      }

      guests.add(
        Guest(
          id: _uuid.v4(),
          name: name.isEmpty ? mobile : name,
          mobile: mobile.isEmpty ? rawMobile : mobile,
          category: cat.isEmpty ? null : cat,
          mainCard: mainCard,
          card2: card2,
          assignedCards: assigned,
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
