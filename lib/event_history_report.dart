import 'dart:convert';

import 'package:archive/archive.dart';

const eventHistoryHeaders = <String>[
  'No.',
  'Date',
  'Location',
  'Door ID',
  'Time Opening',
  'Opening By',
  'Time Closing',
  'Closing By',
  'Zone',
];

class EventHistorySession {
  const EventHistorySession({
    required this.doorKey,
    required this.location,
    required this.doorId,
    required this.zone,
    required this.openingAt,
    required this.openingBy,
    this.closingAt,
    this.closingBy,
  });

  final String doorKey;
  final String location;
  final String doorId;
  final String zone;
  final DateTime openingAt;
  final String openingBy;
  final DateTime? closingAt;
  final String? closingBy;
}

class HistoryEvent {
  const HistoryEvent({
    required this.status,
    required this.timestamp,
    required this.doorKey,
    required this.doorId,
    required this.location,
    required this.zone,
    required this.userName,
  });

  final String status;
  final DateTime? timestamp;
  final String doorKey;
  final String doorId;
  final String location;
  final String zone;
  final String userName;
}

String malaysiaDate(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String malaysiaTime(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

List<EventHistorySession> matchDoorSessions(List<HistoryEvent> events) {
  final sorted = List<HistoryEvent>.from(events)
    ..sort((a, b) {
      final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });

  final openByDoor = <String, List<EventHistorySession>>{};
  final sessions = <EventHistorySession>[];

  for (final event in sorted) {
    if (event.timestamp == null) continue;
    final key = event.doorKey;
    if (key.isEmpty) continue;

    if (event.status == 'opened') {
      final session = EventHistorySession(
        doorKey: key,
        location: event.location,
        doorId: event.doorId,
        zone: event.zone,
        openingAt: event.timestamp!,
        openingBy: event.userName,
      );
      sessions.add(session);
      openByDoor.putIfAbsent(key, () => []).add(session);
    } else if (event.status == 'closed') {
      final openSessions = openByDoor[key];
      if (openSessions == null || openSessions.isEmpty) continue;
      final index = sessions.indexOf(openSessions.removeAt(0));
      if (index >= 0) {
        final opening = sessions[index];
        sessions[index] = EventHistorySession(
          doorKey: opening.doorKey,
          location: opening.location.isNotEmpty ? opening.location : event.location,
          doorId: opening.doorId.isNotEmpty ? opening.doorId : event.doorId,
          zone: opening.zone.isNotEmpty ? opening.zone : event.zone,
          openingAt: opening.openingAt,
          openingBy: opening.openingBy,
          closingAt: event.timestamp,
          closingBy: event.userName,
        );
      }
    }
  }
  sessions.sort((a, b) => b.openingAt.compareTo(a.openingAt));
  return sessions;
}

List<int> buildEventHistoryXlsx(List<EventHistorySession> sessions) {
  const headers = eventHistoryHeaders;

  final sheetRows = StringBuffer();
  sheetRows.write('<row r="1" ht="24" customHeight="1">');
  for (var c = 0; c < headers.length; c++) {
    sheetRows.write('<c r="${_columnName(c)}1" s="1" t="inlineStr"><is><t>${_xml(headers[c])}</t></is></c>');
  }
  sheetRows.write('</row>');

  for (var i = 0; i < sessions.length; i++) {
    final session = sessions[i];
    final r = i + 2;
    sheetRows.write('<row r="$r" ht="20" customHeight="1">');
    sheetRows.write(_stringCell(i + 1, r, 0, 2));
    sheetRows.write(_stringCell(malaysiaDate(session.openingAt), r, 1, 2));
    sheetRows.write(_stringCell(session.location, r, 2, 2));
    sheetRows.write(_stringCell(session.doorId, r, 3, 2));
    sheetRows.write(_stringCell(malaysiaTime(session.openingAt), r, 4, 3));
    sheetRows.write(_stringCell(session.openingBy, r, 5, 3));
    sheetRows.write(_stringCell(session.closingAt == null ? '' : malaysiaTime(session.closingAt!), r, 6, 4));
    sheetRows.write(_stringCell(session.closingBy ?? '', r, 7, 4));
    sheetRows.write(_stringCell(session.zone, r, 8, 2));
    sheetRows.write('</row>');
  }

  final sheet = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>
  <sheetFormatPr defaultRowHeight="15"/>
  <cols>
    <col min="1" max="1" width="7" customWidth="1"/><col min="2" max="2" width="13" customWidth="1"/>
    <col min="3" max="3" width="28" customWidth="1"/><col min="4" max="4" width="16" customWidth="1"/>
    <col min="5" max="5" width="15" customWidth="1"/><col min="6" max="6" width="22" customWidth="1"/>
    <col min="7" max="7" width="15" customWidth="1"/><col min="8" max="8" width="22" customWidth="1"/>
    <col min="9" max="9" width="16" customWidth="1"/>
  </cols>
  <sheetData>${sheetRows.toString()}</sheetData>
  <autoFilter ref="A1:I${sessions.isEmpty ? 1 : sessions.length + 1}"/>
  <pageMargins left="0.25" right="0.25" top="0.5" bottom="0.5" header="0.2" footer="0.2"/>
  <pageSetup paperSize="9" orientation="landscape" fitToWidth="1" fitToHeight="0"/>
  <sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>
</worksheet>''';

  final archive = Archive()
    ..addFile(ArchiveFile('[Content_Types].xml', 0, utf8.encode(_contentTypes())))
    ..addFile(ArchiveFile('_rels/.rels', 0, utf8.encode(_rootRels())))
    ..addFile(ArchiveFile('xl/workbook.xml', 0, utf8.encode(_workbook())))
    ..addFile(ArchiveFile('xl/_rels/workbook.xml.rels', 0, utf8.encode(_workbookRels())))
    ..addFile(ArchiveFile('xl/styles.xml', 0, utf8.encode(_styles())))
    ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', 0, utf8.encode(sheet)));

  return ZipEncoder().encode(archive);
}

String _stringCell(Object value, int row, int column, int style) {
  final c = _columnName(column);
  return '<c r="$c$row" s="$style" t="inlineStr"><is><t>${_xml(value.toString())}</t></is></c>';
}

String _columnName(int index) => String.fromCharCode(65 + index);

String _xml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

String _contentTypes() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>''';

String _rootRels() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';

String _workbook() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Event History" sheetId="1" r:id="rId1"/></sheets></workbook>''';

String _workbookRels() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

String _styles() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="4"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font><font><sz val="11"/><color rgb="FF166534"/><name val="Calibri"/></font><font><sz val="11"/><color rgb="FF991B1B"/><name val="Calibri"/></font></fonts><fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF2F5596"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFE1F4EC"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFFDE2E2"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellXfs count="5"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="2" fillId="3" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="3" fillId="4" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf></cellXfs></styleSheet>''';
