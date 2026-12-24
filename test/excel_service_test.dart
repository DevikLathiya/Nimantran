import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimantran/services/excel_service.dart';

Uint8List _buildSampleXlsx() {
  final archive = Archive();

  void addXml(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addXml(
    'xl/styles.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <numFmts count="1"><numFmt numFmtId="0" formatCode="General"/></numFmts>
</styleSheet>''',
  );

  addXml(
    'xl/sharedStrings.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <si><t>NAME</t></si>
  <si><t>CATAGORY</t></si>
  <si><t>Mobile</t></si>
  <si><t>મધુભાઈ પરશોત્તમભાઈ લાઠિયા</t></si>
  <si><t>Family</t></si>
  <si><t>અલ્પેશભાઈ મધુભાઈ લાઠિયા</t></si>
</sst>''',
  );

  addXml(
    'xl/workbook.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
          xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
    <sheet name="ALL NAME" sheetId="1" r:id="rId1"/>
    <sheet name="FINAL ONLY NAME" sheetId="2" r:id="rId2"/>
  </sheets>
</workbook>''',
  );

  addXml(
    'xl/_rels/workbook.xml.rels',
    '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Target="worksheets/sheet2.xml"/>
</Relationships>''',
  );

  addXml(
    'xl/worksheets/sheet1.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="s"><v>0</v></c>
      <c r="B1" t="s"><v>1</v></c>
      <c r="C1" t="s"><v>2</v></c>
    </row>
    <row r="3">
      <c r="A3" t="s"><v>3</v></c>
      <c r="B3" t="s"><v>4</v></c>
      <c r="C3"><v>9.974638735E9</v></c>
    </row>
    <row r="4">
      <c r="A4" t="s"><v>5</v></c>
      <c r="C4"><v>8200661210</v></c>
    </row>
  </sheetData>
</worksheet>''',
  );

  addXml(
    'xl/worksheets/sheet2.xml',
    '''<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="s"><v>0</v></c>
      <c r="B1" t="s"><v>1</v></c>
      <c r="C1" t="s"><v>2</v></c>
    </row>
    <row r="3">
      <c r="A3" t="s"><v>3</v></c>
      <c r="C3"><v>9876543210.0</v></c>
    </row>
  </sheetData>
</worksheet>''',
  );

  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  test('ExcelService.parseExcelBytes parses multi-sheet xlsx with numFmtId=0 and sparse mobile cells', () {
    final bytes = _buildSampleXlsx();
    final sheets = ExcelService.parseExcelBytes(bytes);

    expect(sheets.length, 2);
    expect(sheets[0].sheetName, 'ALL NAME');
    expect(sheets[0].guests.length, 2);
    expect(sheets[0].guests[0].name, 'મધુભાઈ પરશોત્તમભાઈ લાઠિયા');
    expect(sheets[0].guests[0].category, 'Family');
    expect(sheets[0].guests[0].mobile, '9974638735');
    expect(sheets[0].guests[1].name, 'અલ્પેશભાઈ મધુભાઈ લાઠિયા');
    expect(sheets[0].guests[1].mobile, '8200661210');

    expect(sheets[1].sheetName, 'FINAL ONLY NAME');
    expect(sheets[1].guests.length, 1);
    expect(sheets[1].guests[0].mobile, '9876543210');
  });
}
