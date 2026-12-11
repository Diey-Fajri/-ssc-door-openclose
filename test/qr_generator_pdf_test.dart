import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ssc_door_openclose/door_model.dart';
import 'package:ssc_door_openclose/qr_generator_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  DoorModel door({
    required String documentId,
    required String qrId,
    required String doorId,
    required String location,
    required bool active,
    String locationType = 'mall',
  }) {
    return DoorModel(
      documentId: documentId,
      qrId: qrId,
      doorId: doorId,
      location: location,
      zone: 'ZONE A',
      locationType: locationType,
      level: 'GROUND',
      doorGroup: 'TEST',
      status: 'closed',
      active: active,
      lastHistoryId: '',
      importedAt: null,
    );
  }

  test('general filters include new Mall, Hyper, and inactive doors', () {
    final doors = <DoorModel>[
      door(
        documentId: 'NEW-MALL',
        qrId: 'NEW-MALL',
        doorId: 'M1',
        location: 'New Mall Door',
        active: true,
      ),
      door(
        documentId: 'SSC-D0022',
        qrId: 'SSC-D0022',
        doorId: 'H1',
        location: 'New Hyper Door',
        active: true,
        locationType: 'hyper',
      ),
      door(
        documentId: 'NEW-INACTIVE',
        qrId: 'NEW-INACTIVE',
        doorId: 'I1',
        location: 'Inactive Door',
        active: false,
      ),
    ];

    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: false,
        filter: 'all',
        search: '',
      ).length,
      2,
    );
    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: true,
        filter: 'all',
        search: '',
      ).length,
      3,
    );
    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: true,
        filter: 'mall',
        search: '',
      ).length,
      2,
    );
    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: true,
        filter: 'hyper',
        search: '',
      ).length,
      1,
    );
  });

  test('search and Select All operate on the final filtered door list', () {
    final doors = <DoorModel>[
      door(
        documentId: 'NEW-MALL',
        qrId: 'NEW-MALL',
        doorId: 'M1',
        location: 'North Entrance',
        active: true,
      ),
      door(
        documentId: 'NEW-HYPER',
        qrId: 'NEW-HYPER',
        doorId: 'H1',
        location: 'Hyper Service Door',
        active: true,
        locationType: 'hyper',
      ),
      door(
        documentId: 'NEW-INACTIVE',
        qrId: 'NEW-INACTIVE',
        doorId: 'I1',
        location: 'Inactive Store Door',
        active: false,
      ),
    ];

    final searchResult = filterQrGeneratorDoors(
      doors,
      includeInactive: true,
      filter: 'all',
      search: 'service',
    );
    expect(searchResult, hasLength(1));
    expect(searchResult.first.qrId, 'NEW-HYPER');

    final shown = filterQrGeneratorDoors(
      doors,
      includeInactive: true,
      filter: 'all',
      search: '',
    );
    expect(selectAllQrGeneratorDoors(shown), {
      'NEW-MALL',
      'NEW-HYPER',
      'NEW-INACTIVE',
    });
  });

  test('edited door information is refreshed in filtered results', () {
    final original = door(
      documentId: 'EDIT-1',
      qrId: 'EDIT-1',
      doorId: 'OLD-ID',
      location: 'Old Location',
      active: true,
    );
    final edited = door(
      documentId: 'EDIT-1',
      qrId: 'EDIT-1',
      doorId: 'NEW-ID',
      location: 'Updated Location',
      active: true,
    );

    expect(
      filterQrGeneratorDoors(
        [original],
        includeInactive: true,
        filter: 'all',
        search: 'old',
      ),
      hasLength(1),
    );
    expect(
      filterQrGeneratorDoors(
        [edited],
        includeInactive: true,
        filter: 'all',
        search: 'old',
      ),
      isEmpty,
    );
    expect(
      filterQrGeneratorDoors(
        [edited],
        includeInactive: true,
        filter: 'all',
        search: 'updated',
      ),
      hasLength(1),
    );
  });

  test(
    'existing doors remain visible and active classification is preserved',
    () {
      final doors = <DoorModel>[
        door(
          documentId: 'SSC-D0001',
          qrId: 'SSC-D0001',
          doorId: '282',
          location: 'Existing Mall Door',
          active: true,
        ),
        door(
          documentId: 'SSC-D0132',
          qrId: 'SSC-D0132',
          doorId: 'Escalator',
          location: 'ESCALATOR / WALKALATOR',
          active: true,
        ),
      ];

      final shown = filterQrGeneratorDoors(
        doors,
        includeInactive: false,
        filter: 'all',
        search: '',
      );
      expect(
        shown.map((door) => door.qrId),
        containsAll(['SSC-D0001', 'SSC-D0132']),
      );
    },
  );

  test('QR image bytes can be embedded in an A4 PDF with 3 cm size', () async {
    final painter = QrPainter(
      data: 'SSC-D0132',
      version: QrVersions.auto,
      gapless: true,
    );

    final byteData = await painter.toImageData(2048);
    expect(byteData, isNotNull);

    final bytes = Uint8List.view(
      byteData!.buffer,
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final image = pw.MemoryImage(bytes);

    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Center(
          child: pw.Image(
            image,
            width: 30 * PdfPageFormat.mm,
            height: 30 * PdfPageFormat.mm,
          ),
        ),
      ),
    );

    expect(await pdf.save(), isNotEmpty);
  });

  test('QR ID formatting variants can find SSC-D0132', () {
    final doors = <DoorModel>[
      door(
        documentId: 'SSC-D0132',
        qrId: 'SSC-D0132',
        doorId: 'Escalator',
        location: 'ESCALATOR / WALKALATOR',
        active: true,
      ),
    ];

    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: false,
        filter: 'all',
        search: 'QRSSC-0132',
      ).map((door) => door.qrId),
      contains('SSC-D0132'),
    );
  });

  test('QR labels include the door ID', () {
    final escDoor = door(
      documentId: 'SSC-D0132',
      qrId: 'SSC-D0132',
      doorId: 'Escalator',
      location: 'ESCALATOR / WALKALATOR',
      active: true,
    );

    expect(formatQrDoorId(escDoor), 'Door ID: Escalator');

    final missingDoorId = door(
      documentId: 'NO-DOOR-ID',
      qrId: 'NO-DOOR-ID',
      doorId: '',
      location: 'Test Door',
      active: true,
    );
    expect(formatQrDoorId(missingDoorId), 'Door ID: -');
  });

  test('newly added doors follow their saved location type', () {
    final doors = <DoorModel>[
      door(
        documentId: 'NEW-HYPER',
        qrId: 'NEW-HYPER',
        doorId: 'H1',
        location: 'New Hyper Door',
        active: true,
        locationType: 'hyper',
      ),
      door(
        documentId: 'NEW-MALL',
        qrId: 'NEW-MALL',
        doorId: 'M1',
        location: 'New Mall Door',
        active: true,
        locationType: 'mall',
      ),
    ];

    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: true,
        filter: 'hyper',
        search: '',
      ).map((door) => door.qrId),
      contains('NEW-HYPER'),
    );
    expect(
      filterQrGeneratorDoors(
        doors,
        includeInactive: true,
        filter: 'mall',
        search: '',
      ).map((door) => door.qrId),
      contains('NEW-MALL'),
    );
  });

  test('QR Generator sorts doors by QR ID number', () {
    final doors = <DoorModel>[
      door(
        documentId: 'SSC-D10',
        qrId: 'SSC-D10',
        doorId: '10',
        location: 'Door Ten',
        active: true,
      ),
      door(
        documentId: 'SSC-D2',
        qrId: 'SSC-D2',
        doorId: '2',
        location: 'Door Two',
        active: true,
      ),
      door(
        documentId: 'SSC-D1',
        qrId: 'SSC-D1',
        doorId: '1',
        location: 'Door One',
        active: true,
      ),
    ];

    final shown = filterQrGeneratorDoors(
      doors,
      includeInactive: false,
      filter: 'all',
      search: '',
    );

    expect(shown.map((item) => item.qrId), ['SSC-D1', 'SSC-D2', 'SSC-D10']);
  });
}
