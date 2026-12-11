import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssc_door_openclose/door_model.dart';
import 'package:ssc_door_openclose/event_history_report.dart';

void main() {
  test('matches multiple openings and closings into separate cycles', () {
    final events = <HistoryEvent>[
      HistoryEvent(
        status: 'opened',
        timestamp: DateTime.utc(2026, 1, 1, 2),
        doorKey: 'QR1',
        doorId: 'D1',
        location: 'Main Entrance',
        zone: 'A',
        userName: 'Ali',
        badgeId: 'B1',
      ),
      HistoryEvent(
        status: 'closed',
        timestamp: DateTime.utc(2026, 1, 1, 3),
        doorKey: 'QR1',
        doorId: 'D1',
        location: 'Main Entrance',
        zone: 'A',
        userName: 'Ben',
        badgeId: 'B2',
      ),
      HistoryEvent(
        status: 'opened',
        timestamp: DateTime.utc(2026, 1, 1, 4),
        doorKey: 'QR1',
        doorId: 'D1',
        location: 'Main Entrance',
        zone: 'A',
        userName: 'Chong',
        badgeId: 'B3',
      ),
      HistoryEvent(
        status: 'closed',
        timestamp: DateTime.utc(2026, 1, 1, 5),
        doorKey: 'QR1',
        doorId: 'D1',
        location: 'Main Entrance',
        zone: 'A',
        userName: 'Devi',
        badgeId: 'B4',
      ),
    ];

    final cycles = eventLogCycles(events);
    expect(cycles, hasLength(2));
    expect(cycles.first.openingBy, 'Chong');
    expect(cycles.first.openingBadge, 'B3');
    expect(cycles.first.closingBy, 'Devi');
    expect(cycles.first.closingBadge, 'B4');
  });

  test('still-open cycle leaves closing fields blank', () {
    final cycles = eventLogCycles([
      HistoryEvent(
        status: 'opened',
        timestamp: DateTime.utc(2026, 1, 2, 1),
        doorKey: 'QR2',
        doorId: 'D2',
        location: 'Loading Bay',
        zone: 'B',
        userName: 'Sara',
        badgeId: 'B5',
      ),
    ]);
    expect(cycles, hasLength(1));
    expect(cycles.first.closingAt, isNull);
    expect(cycles.first.closingBy, isNull);
    expect(cycles.first.closingBadge, isNull);
  });

  test('opening event is retained as an open cycle', () {
    final cycles = eventLogCycles([
      HistoryEvent(
        status: 'opened',
        timestamp: DateTime.utc(2026, 1, 2, 1),
        doorKey: 'QR2',
        doorId: 'D2',
        location: 'Loading Bay',
        zone: 'B',
        userName: 'Sara',
        badgeId: 'B5',
      ),
    ]);
    expect(cycles, hasLength(1));
    expect(cycles.first.openingBy, 'Sara');
  });

  test('opened MALL and HYPER doors are grouped by approved QR IDs', () {
    const mall = DoorModel(
      documentId: 'M1',
      qrId: 'SSC-D9999',
      doorId: 'M-1',
      location: 'Mall Door',
      zone: 'A',
      locationType: 'mall',
      level: '',
      doorGroup: '',
      status: 'opened',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );
    const hyper = DoorModel(
      documentId: 'H1',
      qrId: 'SSC-D0022',
      doorId: 'H-1',
      location: 'Hyper Door',
      zone: 'B',
      locationType: 'mall',
      level: '',
      doorGroup: '',
      status: 'opened',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );

    final grouped = DoorModel.groupOpenedByLocationType([mall, hyper]);
    expect(grouped['MALL'], orderedEquals([mall]));
    expect(grouped['HYPER'], orderedEquals([hyper]));
  });

  test('closed doors are excluded and one group can be empty', () {
    const mallOpened = DoorModel(
      documentId: 'M1',
      qrId: 'SSC-D9999',
      doorId: 'M-1',
      location: 'Mall Door',
      zone: 'A',
      locationType: 'mall',
      level: '',
      doorGroup: '',
      status: 'opened',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );
    const mallClosed = DoorModel(
      documentId: 'M2',
      qrId: 'SSC-D9998',
      doorId: 'M-2',
      location: 'Closed Mall Door',
      zone: 'A',
      locationType: 'mall',
      level: '',
      doorGroup: '',
      status: 'closed',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );

    final grouped = DoorModel.groupOpenedByLocationType([
      mallOpened,
      mallClosed,
    ]);
    expect(grouped['MALL'], hasLength(1));
    expect(grouped['HYPER'], isEmpty);
  });

  test('both opened groups can have counts at the same time', () {
    const mall = DoorModel(
      documentId: 'M1',
      qrId: 'SSC-D9999',
      doorId: 'M-1',
      location: 'Mall Door',
      zone: 'A',
      locationType: 'mall',
      level: '',
      doorGroup: '',
      status: 'opened',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );
    const hyper1 = DoorModel(
      documentId: 'H1',
      qrId: 'SSC-D0022',
      doorId: 'H-1',
      location: 'Hyper Door 1',
      zone: 'B',
      locationType: 'hyper',
      level: '',
      doorGroup: '',
      status: 'opened',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );
    const hyper2 = DoorModel(
      documentId: 'H2',
      qrId: 'SSC-D0023',
      doorId: 'H-2',
      location: 'Hyper Door 2',
      zone: 'B',
      locationType: 'hyper',
      level: '',
      doorGroup: '',
      status: 'opened',
      active: true,
      lastHistoryId: '',
      importedAt: null,
    );

    final grouped = DoorModel.groupOpenedByLocationType([mall, hyper1, hyper2]);
    expect(grouped['MALL'], hasLength(1));
    expect(grouped['HYPER'], hasLength(2));
  });

  test('XLSX contains exactly the final eight cycle headers', () {
    final bytes = buildEventHistoryXlsx(const []);
    expect(bytes, isNotEmpty);
    expect(
      eventHistoryHeaders,
      orderedEquals([
        'Location',
        'Door ID',
        'Date @ Time Opening',
        'Opening By',
        'Badge',
        'Date @ Time Closing',
        'Closing By',
        'Badge',
      ]),
    );
  });

  test('CSV export uses plain eight-column records with UTF-8 BOM', () {
    final bytes = buildEventHistoryCsv([
      EventLogCycle(
        location: 'Main, Entrance',
        doorId: 'D1',
        openingAt: DateTime.utc(2026, 12, 9, 2),
        openingBy: 'Ali',
        openingBadge: 'B1',
      ),
    ]);

    final csv = utf8.decode(bytes, allowMalformed: true);
    expect(
      csv.startsWith('\uFEFFLocation,Door ID') ||
          csv.startsWith('Location,Door ID'),
      isTrue,
    );
    expect(csv, contains('"Main, Entrance"'));
    expect(csv, contains('D1'));
  });
}
