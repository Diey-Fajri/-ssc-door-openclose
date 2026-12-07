import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssc_door_openclose/door_model.dart';
import 'package:ssc_door_openclose/event_history_report.dart';

void main() {
  test('matches openings and closings into separate sessions', () {
    final events = <HistoryEvent>[
      HistoryEvent(status: 'opened', timestamp: DateTime.utc(2026, 1, 1, 2), doorKey: 'QR1', doorId: 'D1', location: 'Main Entrance', zone: 'A', userName: 'Ali'),
      HistoryEvent(status: 'closed', timestamp: DateTime.utc(2026, 1, 1, 3), doorKey: 'QR1', doorId: 'D1', location: 'Main Entrance', zone: 'A', userName: 'Ben'),
      HistoryEvent(status: 'opened', timestamp: DateTime.utc(2026, 1, 1, 4), doorKey: 'QR1', doorId: 'D1', location: 'Main Entrance', zone: 'A', userName: 'Chong'),
      HistoryEvent(status: 'closed', timestamp: DateTime.utc(2026, 1, 1, 5), doorKey: 'QR1', doorId: 'D1', location: 'Main Entrance', zone: 'A', userName: 'Devi'),
    ];

    final sessions = matchDoorSessions(events);
    expect(sessions, hasLength(2));
    expect(sessions[0].closingBy, 'Devi');
    expect(sessions[1].closingBy, 'Ben');
  });

  test('currently opened session has blank closing fields', () {
    final sessions = matchDoorSessions([
      HistoryEvent(status: 'opened', timestamp: DateTime.utc(2026, 1, 2, 1), doorKey: 'QR2', doorId: 'D2', location: 'Loading Bay', zone: 'B', userName: 'Sara'),
    ]);
    expect(sessions, hasLength(1));
    expect(sessions.first.closingAt, isNull);
    expect(sessions.first.closingBy, isNull);
  });

  test('XLSX contains exactly the nine required headers', () {
    final bytes = buildEventHistoryXlsx(const []);
    expect(bytes, isNotEmpty);
    expect(eventHistoryHeaders, orderedEquals(['No.', 'Date', 'Location', 'Door ID', 'Time Opening', 'Opening By', 'Time Closing', 'Closing By', 'Zone']));

    final encoded = ascii.decode(bytes, allowInvalid: true);
    expect(encoded, isNot(contains('Level')));
  });

  test('Malaysia local time conversion', () {
    expect(malaysiaDate(DateTime.utc(2026, 1, 1, 17, 30)), '02/01/2026');
    expect(malaysiaTime(DateTime.utc(2026, 1, 1, 17, 30)), '01:30');
  });

  test('date and time formatting uses dd/mm/yyyy and 24-hour HH:mm', () {
    final utc = DateTime.utc(2026, 12, 7, 17, 5);
    expect(malaysiaDate(utc), '08/12/2026');
    expect(malaysiaTime(utc), '01:05');
    expect(malaysiaTime(DateTime.utc(2026, 12, 7, 16, 59)), '00:59');
  });

  test('opened MALL and HYPER doors are grouped by approved QR IDs', () {
    const mall = DoorModel(documentId: 'M1', qrId: 'SSC-D9999', doorId: 'M-1', location: 'Mall Door', zone: 'A', locationType: 'mall', level: '', doorGroup: '', status: 'opened', active: true, lastHistoryId: '', importedAt: null);
    const hyper = DoorModel(documentId: 'H1', qrId: 'SSC-D0022', doorId: 'H-1', location: 'Hyper Door', zone: 'B', locationType: 'mall', level: '', doorGroup: '', status: 'opened', active: true, lastHistoryId: '', importedAt: null);

    final grouped = DoorModel.groupOpenedByLocationType([mall, hyper]);
    expect(grouped['MALL'], orderedEquals([mall]));
    expect(grouped['HYPER'], orderedEquals([hyper]));
  });

  test('closed doors are excluded and one group can be empty', () {
    const mallOpened = DoorModel(documentId: 'M1', qrId: 'SSC-D9999', doorId: 'M-1', location: 'Mall Door', zone: 'A', locationType: 'mall', level: '', doorGroup: '', status: 'opened', active: true, lastHistoryId: '', importedAt: null);
    const mallClosed = DoorModel(documentId: 'M2', qrId: 'SSC-D9998', doorId: 'M-2', location: 'Closed Mall Door', zone: 'A', locationType: 'mall', level: '', doorGroup: '', status: 'closed', active: true, lastHistoryId: '', importedAt: null);

    final grouped = DoorModel.groupOpenedByLocationType([mallOpened, mallClosed]);
    expect(grouped['MALL'], hasLength(1));
    expect(grouped['HYPER'], isEmpty);
  });

  test('both opened groups can have counts at the same time', () {
    const mall = DoorModel(documentId: 'M1', qrId: 'SSC-D9999', doorId: 'M-1', location: 'Mall Door', zone: 'A', locationType: 'mall', level: '', doorGroup: '', status: 'opened', active: true, lastHistoryId: '', importedAt: null);
    const hyper1 = DoorModel(documentId: 'H1', qrId: 'SSC-D0022', doorId: 'H-1', location: 'Hyper Door 1', zone: 'B', locationType: 'hyper', level: '', doorGroup: '', status: 'opened', active: true, lastHistoryId: '', importedAt: null);
    const hyper2 = DoorModel(documentId: 'H2', qrId: 'SSC-D0023', doorId: 'H-2', location: 'Hyper Door 2', zone: 'B', locationType: 'hyper', level: '', doorGroup: '', status: 'opened', active: true, lastHistoryId: '', importedAt: null);

    final grouped = DoorModel.groupOpenedByLocationType([mall, hyper1, hyper2]);
    expect(grouped['MALL'], hasLength(1));
    expect(grouped['HYPER'], hasLength(2));
  });
}
