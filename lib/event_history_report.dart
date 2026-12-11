import 'dart:convert';

import 'package:archive/archive.dart';

const eventHistoryHeaders = <String>[
  'Location',
  'Door ID',
  'Date @ Time Opening',
  'Opening By',
  'Badge',
  'Date @ Time Closing',
  'Closing By',
  'Badge',
];

class EventLogCycle {
  const EventLogCycle({
    required this.location,
    required this.doorId,
    required this.openingAt,
    required this.openingBy,
    required this.openingBadge,
    this.closingAt,
    this.closingBy,
    this.closingBadge,
  });

  final String location;
  final String doorId;
  final DateTime openingAt;
  final String openingBy;
  final String openingBadge;
  final DateTime? closingAt;
  final String? closingBy;
  final String? closingBadge;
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
    this.badgeId = '',
  });

  final String status;
  final DateTime? timestamp;
  final String doorKey;
  final String doorId;
  final String location;
  final String zone;
  final String userName;
  final String badgeId;
}

String malaysiaDate(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String malaysiaTime(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String malaysiaDateTime(DateTime value) {
  final local = value.toUtc().add(const Duration(hours: 8));
  final date =
      '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  final time =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  return '$date @ $time';
}

List<EventLogCycle> eventLogCycles(List<HistoryEvent> events) {
  final sorted = List<HistoryEvent>.from(events)
    ..sort((a, b) {
      final aTime = a.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.timestamp ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });

  final openByDoor = <String, List<EventLogCycle>>{};
  final cycles = <EventLogCycle>[];

  for (final event in sorted) {
    if (event.timestamp == null) continue;
    final status = event.status.toLowerCase().trim();
    final doorKey = event.doorKey.isNotEmpty ? event.doorKey : event.doorId;
    if (doorKey.isEmpty) continue;

    if (status == 'opened') {
      final cycle = EventLogCycle(
        location: event.location,
        doorId: event.doorId,
        openingAt: event.timestamp!,
        openingBy: event.userName,
        openingBadge: event.badgeId,
      );
      cycles.add(cycle);
      openByDoor.putIfAbsent(doorKey, () => []).add(cycle);
    } else if (status == 'closed') {
      final openCycles = openByDoor[doorKey];
      if (openCycles == null || openCycles.isEmpty) continue;

      final opening = openCycles.removeAt(0);
      final cycleIndex = cycles.indexOf(opening);
      if (cycleIndex >= 0) {
        cycles[cycleIndex] = EventLogCycle(
          location: opening.location.isNotEmpty
              ? opening.location
              : event.location,
          doorId: opening.doorId.isNotEmpty ? opening.doorId : event.doorId,
          openingAt: opening.openingAt,
          openingBy: opening.openingBy,
          openingBadge: opening.openingBadge,
          closingAt: event.timestamp,
          closingBy: event.userName,
          closingBadge: event.badgeId,
        );
      }
    }
  }

  cycles.sort((a, b) => b.openingAt.compareTo(a.openingAt));
  return cycles;
}

List<int> buildEventHistoryCsv(List<EventLogCycle> cycles) {
  final rows = <List<String>>[
    eventHistoryHeaders,
    for (final cycle in cycles)
      <String>[
        cycle.location,
        cycle.doorId,
        malaysiaDateTime(cycle.openingAt),
        cycle.openingBy,
        cycle.openingBadge,
        cycle.closingAt != null ? malaysiaDateTime(cycle.closingAt!) : '',
        cycle.closingBy ?? '',
        cycle.closingBadge ?? '',
      ],
  ];

  final buffer = StringBuffer('\uFEFF');
  for (var i = 0; i < rows.length; i++) {
    buffer.write(rows[i].map(_csvField).join(','));
    if (i != rows.length - 1) buffer.write('\r\n');
  }
  return utf8.encode(buffer.toString());
}

String _csvField(String value) {
  final needsQuotes =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\r') ||
      value.contains('\n');
  if (!needsQuotes) return value;
  return '"${value.replaceAll('"', '""')}"';
}

List<int> buildEventHistoryXlsx(List<EventLogCycle> cycles) {
  const headers = eventHistoryHeaders;

  final sheetRows = StringBuffer();
  sheetRows.write('<row r="1" ht="24" customHeight="1">');
  for (var c = 0; c < headers.length; c++) {
    sheetRows.write(
      '<c r="${_columnName(c)}1" s="1" t="inlineStr"><is><t>${_xml(headers[c])}</t></is></c>',
    );
  }
  sheetRows.write('</row>');

  for (var i = 0; i < cycles.length; i++) {
    final cycle = cycles[i];
    final r = i + 2;
    final striped = i.isOdd ? 6 : 5;
    sheetRows.write('<row r="$r" ht="21" customHeight="1">');
    sheetRows.write(_stringCell(cycle.location, r, 0, i.isEven ? 7 : 8));
    sheetRows.write(_stringCell(cycle.doorId, r, 1, striped));
    sheetRows.write(
      _stringCell(malaysiaDateTime(cycle.openingAt), r, 2, striped),
    );
    sheetRows.write(_stringCell(cycle.openingBy, r, 3, striped));
    sheetRows.write(_stringCell(cycle.openingBadge, r, 4, striped));
    sheetRows.write(
      _stringCell(
        cycle.closingAt != null ? malaysiaDateTime(cycle.closingAt!) : '',
        r,
        5,
        striped,
      ),
    );
    sheetRows.write(_stringCell(cycle.closingBy ?? '', r, 6, striped));
    sheetRows.write(_stringCell(cycle.closingBadge ?? '', r, 7, striped));
    sheetRows.write('</row>');
  }

  final widths = _autoColumnWidths(cycles);

  final sheet =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>
  <dimension ref="A1:H${cycles.isEmpty ? 1 : cycles.length + 1}"/>
  <sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>
  <sheetFormatPr defaultRowHeight="15"/>
  <cols>
${List.generate(widths.length, (i) => '    <col min="${i + 1}" max="${i + 1}" width="${widths[i]}" customWidth="1"/>').join('\n')}
  </cols>
  <sheetData>${sheetRows.toString()}</sheetData>
  <autoFilter ref="A1:H${cycles.isEmpty ? 1 : cycles.length + 1}"/>
  <pageMargins left="0.25" right="0.25" top="0.5" bottom="0.5" header="0.2" footer="0.2"/>
  <pageSetup paperSize="9" orientation="landscape" fitToWidth="1" fitToHeight="0"/>
</worksheet>''';

  final archive = Archive()
    ..addFile(
      ArchiveFile('[Content_Types].xml', 0, utf8.encode(_contentTypes())),
    )
    ..addFile(ArchiveFile('_rels/.rels', 0, utf8.encode(_rootRels())))
    ..addFile(ArchiveFile('xl/workbook.xml', 0, utf8.encode(_workbook())))
    ..addFile(
      ArchiveFile(
        'xl/_rels/workbook.xml.rels',
        0,
        utf8.encode(_workbookRels()),
      ),
    )
    ..addFile(ArchiveFile('xl/styles.xml', 0, utf8.encode(_styles())))
    ..addFile(ArchiveFile('xl/worksheets/sheet1.xml', 0, utf8.encode(sheet)));

  return ZipEncoder().encode(archive);
}

String _stringCell(Object value, int row, int column, int style) {
  final c = _columnName(column);
  return '<c r="$c$row" s="$style" t="inlineStr"><is><t>${_xml(value.toString())}</t></is></c>';
}

String _columnName(int index) => String.fromCharCode(65 + index);

String _xml(String value) {
  final safe = value
      .replaceAll('\r', '')
      .replaceAll('\n', ' ')
      .runes
      .where((r) => r == 0x09 || r == 0x0A || r >= 0x20)
      .map(String.fromCharCode)
      .join();
  return safe
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

String _contentTypes() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>''';

String _rootRels() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';

String _workbook() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Event History" sheetId="1" r:id="rId1"/></sheets></workbook>''';

String _workbookRels() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

String _styles() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="4"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FF166534"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FF991B1B"/><name val="Calibri"/></font></fonts><fills count="7"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF2F5596"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFE1F4EC"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFFDE2E2"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFFFFFFF"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="FFF2F6FC"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom style="thin"><color rgb="FFD9E2F3"/></bottom><diagonal/></border></borders><cellXfs count="9"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="2" fillId="3" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="3" fillId="4" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="0" fillId="5" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="0" fillId="6" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center"/></xf><xf numFmtId="0" fontId="0" fillId="5" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="6" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf></cellXfs></styleSheet>''';

List<double> _autoColumnWidths(List<EventLogCycle> cycles) {
  final widths = eventHistoryHeaders
      .map((header) => header.length.toDouble())
      .toList();
  for (var i = 0; i < cycles.length; i++) {
    final cycle = cycles[i];
    final row = <String>[
      cycle.location,
      cycle.doorId,
      malaysiaDateTime(cycle.openingAt),
      cycle.openingBy,
      cycle.openingBadge,
      cycle.closingAt == null ? '' : malaysiaDateTime(cycle.closingAt!),
      cycle.closingBy ?? '',
      cycle.closingBadge ?? '',
    ];
    for (var c = 0; c < row.length; c++) {
      if (row[c].length > widths[c]) widths[c] = row[c].length.toDouble();
    }
  }
  return widths.map((width) => (width + 2).clamp(12, 38).toDouble()).toList();
}
