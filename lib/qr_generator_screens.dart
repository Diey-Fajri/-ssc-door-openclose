import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'admin_config.dart';
import 'app_theme.dart';
import 'door_model.dart';
import 'reusable_widgets.dart';

String normalizeQrSearch(String value) {
  return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}

bool qrSearchMatches(DoorModel door, String normalizedSearch) {
  if (normalizedSearch.isEmpty) return true;

  final searchable = normalizeQrSearch(
    '${door.documentId} ${door.qrId} ${door.doorId} ${door.location} ${door.zone}',
  );
  if (searchable.contains(normalizedSearch)) return true;

  final searchDigits = RegExp(r'\d+$').firstMatch(normalizedSearch)?.group(0);
  if (searchDigits != null && searchable.contains(searchDigits)) return true;

  return false;
}

int compareQrIds(String first, String second) {
  final firstParts = RegExp(
    r'(\d+|\D+)',
  ).allMatches(first).map((match) => match.group(0)!).toList();
  final secondParts = RegExp(
    r'(\d+|\D+)',
  ).allMatches(second).map((match) => match.group(0)!).toList();

  final length = firstParts.length < secondParts.length
      ? firstParts.length
      : secondParts.length;
  for (var index = 0; index < length; index++) {
    final firstPart = firstParts[index];
    final secondPart = secondParts[index];
    final firstNumber = int.tryParse(firstPart);
    final secondNumber = int.tryParse(secondPart);

    if (firstNumber != null && secondNumber != null) {
      final numberComparison = firstNumber.compareTo(secondNumber);
      if (numberComparison != 0) return numberComparison;
    } else {
      final textComparison = firstPart.toLowerCase().compareTo(
        secondPart.toLowerCase(),
      );
      if (textComparison != 0) return textComparison;
    }
  }

  return firstParts.length.compareTo(secondParts.length);
}

List<DoorModel> filterQrGeneratorDoors(
  Iterable<DoorModel> doors, {
  required bool includeInactive,
  required String filter,
  required String search,
}) {
  final normalizedSearch = normalizeQrSearch(search);
  return doors.where((door) {
    if (!includeInactive && !door.active) return false;
    if (filter != 'all' && door.effectiveLocationType != filter) return false;
    return qrSearchMatches(door, normalizedSearch);
  }).toList()..sort((a, b) => compareQrIds(a.qrId, b.qrId));
}

Set<String> selectAllQrGeneratorDoors(Iterable<DoorModel> shownDoors) {
  return shownDoors.map((door) => door.documentId).toSet();
}

class QrGeneratorPage extends StatefulWidget {
  const QrGeneratorPage({super.key, this.onClose, this.windowsPcAdmin = false});

  final VoidCallback? onClose;
  final bool windowsPcAdmin;

  @override
  State<QrGeneratorPage> createState() => _QrGeneratorPageState();
}

class _QrGeneratorPageState extends State<QrGeneratorPage> {
  final _search = TextEditingController();
  String _filter = 'all';
  bool _includeInactive = false;
  final Set<String> _selected = {};
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _doorsStream;

  @override
  void initState() {
    super.initState();
    _doorsStream = FirebaseFirestore.instance
        .collection('doors')
        .snapshots(includeMetadataChanges: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _isAuthorized =>
      AdminConfig.isAdminUid(FirebaseAuth.instance.currentUser?.uid ?? '') ||
      widget.windowsPcAdmin;

  Future<void> _refreshFromServer() async {
    try {
      await FirebaseFirestore.instance
          .collection('doors')
          .get(const GetOptions(source: Source.server));
    } on FirebaseException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to refresh doors: ${error.code}')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to refresh doors.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthorized) {
      return const Scaffold(
        body: EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Admin access required',
          message: 'This page is available to authorized administrators only.',
        ),
      );
    }

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: widget.onClose == null
              ? null
              : IconButton(
                  tooltip: 'Back to Door Management',
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
          title: const Text(
            'QR Code Generator',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh from server',
              onPressed: _refreshFromServer,
              icon: const Icon(Icons.refresh_rounded),
            ),
            if (widget.onClose != null)
              IconButton(
                tooltip: 'Close',
                onPressed: () {
                  widget.onClose!();
                },
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _doorsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              if (kDebugMode) {
                final error = snapshot.error;
                final uid = FirebaseAuth.instance.currentUser?.uid ?? 'null';
                debugPrint(
                  '[QR-GENERATOR-DIAGNOSTIC] project=${FirebaseFirestore.instance.app.options.projectId} '
                  'uid=$uid collection=doors error=$error',
                );
                if (error is FirebaseException) {
                  debugPrint(
                    '[QR-GENERATOR-DIAGNOSTIC] FirebaseException code=${error.code} message=${error.message ?? 'null'} plugin=${error.plugin}',
                  );
                }
              }
              return const EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'Unable to load doors',
                message: 'Check your connection and try again.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final doors = snapshot.data!.docs
                .map(DoorModel.fromSnapshot)
                .toList();
            final shown = filterQrGeneratorDoors(
              doors,
              includeInactive: _includeInactive,
              filter: _filter,
              search: _search.text,
            );

            final hyperCount = doors.where((door) => door.isHyper).length;
            final mallCount = doors.where((door) => door.isMall).length;

            if (kDebugMode) {
              final rawIds = snapshot.data!.docs.map((doc) => doc.id).join(',');
              final uid = FirebaseAuth.instance.currentUser?.uid ?? 'null';
              debugPrint(
                '[QR-GENERATOR-DIAGNOSTIC] project=${FirebaseFirestore.instance.app.options.projectId} '
                'uid=$uid collection=doors rawDocumentCount=${snapshot.data!.docs.length} '
                'rawDocumentIds=$rawIds fromCache=${snapshot.data!.metadata.isFromCache}',
              );
            }

            if (kDebugMode) {
              final activeCount = doors.where((door) => door.active).length;
              final inactiveCount = doors.length - activeCount;
              final target = doors.where(
                (door) =>
                    door.documentId == 'SSC-D0132' || door.qrId == 'SSC-D0132',
              );
              final targetDoor = target.isEmpty ? null : target.first;
              final targetInSnapshot = targetDoor != null;

              bool? targetRemovedByInactive;
              bool? targetRemovedByType;
              bool? targetRemovedBySearch;

              if (targetDoor != null) {
                targetRemovedByInactive =
                    !_includeInactive && !targetDoor.active;
                targetRemovedByType =
                    _filter != 'all' &&
                    targetDoor.effectiveLocationType != _filter;
                final query = normalizeQrSearch(_search.text);
                targetRemovedBySearch =
                    query.isNotEmpty && !qrSearchMatches(targetDoor, query);
              }

              debugPrint(
                '[QR-GENERATOR-DIAGNOSTIC] total=${doors.length} '
                'active=$activeCount inactive=$inactiveCount '
                'mall=$mallCount hyper=$hyperCount shown=${shown.length} '
                'fromCache=${snapshot.data!.metadata.isFromCache} '
                'includeInactive=$_includeInactive filter=$_filter search=${_search.text.trim()}',
              );
              debugPrint(
                '[QR-GENERATOR-DIAGNOSTIC] SSC-D0132 present=$targetInSnapshot '
                'removedByInactive=${targetRemovedByInactive ?? 'unknown'} '
                'removedByType=${targetRemovedByType ?? 'unknown'} '
                'removedBySearch=${targetRemovedBySearch ?? 'unknown'}',
              );
            }

            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _search,
                          onChanged: (value) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Search',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) {
                              return AlertDialog(
                                title: const Text('Filter by type'),
                                content: SingleChildScrollView(
                                  child: Column(
                                    children: [
                                      ListTile(
                                        title: const Text('All'),
                                        onTap: () {
                                          setState(() {
                                            _filter = 'all';
                                          });
                                          Navigator.of(context).pop();
                                        },
                                      ),
                                      ListTile(
                                        title: const Text('Mall'),
                                        onTap: () {
                                          setState(() {
                                            _filter = 'mall';
                                          });
                                          Navigator.of(context).pop();
                                        },
                                      ),
                                      ListTile(
                                        title: const Text('Hyper'),
                                        onTap: () {
                                          setState(() {
                                            _filter = 'hyper';
                                          });
                                          Navigator.of(context).pop();
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                        child: const Text('Filter'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('Show inactive doors'),
                      Switch(
                        value: _includeInactive,
                        onChanged: (value) {
                          setState(() {
                            _includeInactive = value;
                            _selected.removeWhere(
                              (id) =>
                                  !shown.any((door) => door.documentId == id),
                            );
                          });
                        },
                      ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: shown.isEmpty
                            ? null
                            : () {
                                setState(() {
                                  final shownIds = selectAllQrGeneratorDoors(
                                    shown,
                                  );
                                  final allSelected = shownIds.every(
                                    _selected.contains,
                                  );
                                  if (allSelected) {
                                    _selected.removeAll(shownIds);
                                  } else {
                                    _selected.addAll(shownIds);
                                  }
                                });
                              },
                        child: Text(
                          shown.isNotEmpty &&
                                  shown.every(
                                    (door) =>
                                        _selected.contains(door.documentId),
                                  )
                              ? 'Clear'
                              : 'Select All',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: shown.isEmpty
                              ? null
                              : () => _print(context, shown),
                          child: const Text('Print All'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            final selectedDoors = shown
                                .where(
                                  (door) => _selected.contains(door.documentId),
                                )
                                .toList();
                            if (selectedDoors.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Select at least one door'),
                                ),
                              );
                            } else {
                              _print(context, selectedDoors);
                            }
                          },
                          child: Text(
                            'Print Selected (${shown.where((door) => _selected.contains(door.documentId)).length})',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.separated(
                      itemCount: shown.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final door = shown[index];
                        return ListTile(
                          leading: Checkbox(
                            value: _selected.contains(door.documentId),
                            onChanged: (selected) {
                              setState(() {
                                if (selected == true) {
                                  _selected.add(door.documentId);
                                } else {
                                  _selected.remove(door.documentId);
                                }
                              });
                            },
                          ),
                          title: Text(door.location),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formatQrDoorId(door)),
                              Text('QR ID: ${door.qrId}'),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.print),
                            onPressed: () async {
                              final pdf = pw.Document();
                              final image = await _generateQrImage(door.qrId);
                              pdf.addPage(
                                pw.Page(
                                  pageFormat: PdfPageFormat.a4,
                                  build: (context) => pw.Center(
                                    child: pw.Column(
                                      mainAxisSize: pw.MainAxisSize.min,
                                      crossAxisAlignment:
                                          pw.CrossAxisAlignment.center,
                                      children: [
                                        pw.Image(
                                          image,
                                          width: 30 * PdfPageFormat.mm,
                                          height: 30 * PdfPageFormat.mm,
                                        ),
                                        pw.SizedBox(
                                          height: 2 * PdfPageFormat.mm,
                                        ),
                                        pw.Text(
                                          formatQrDoorId(door),
                                          style: pw.TextStyle(
                                            fontSize: 10,
                                            fontWeight: pw.FontWeight.bold,
                                          ),
                                        ),
                                        pw.SizedBox(
                                          height: 1 * PdfPageFormat.mm,
                                        ),
                                        pw.Text(
                                          'QR ID: ${door.qrId}',
                                          style: pw.TextStyle(
                                            fontSize: 9,
                                            fontWeight: pw.FontWeight.bold,
                                          ),
                                        ),
                                        pw.SizedBox(
                                          height: 1 * PdfPageFormat.mm,
                                        ),
                                        pw.Text(
                                          door.location.isEmpty
                                              ? 'Unnamed door'
                                              : door.location,
                                          style: const pw.TextStyle(
                                            fontSize: 8,
                                          ),
                                          textAlign: pw.TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );

                              await Printing.layoutPdf(
                                name: 'SSC_Door_QR_${door.qrId}.pdf',
                                onLayout: (PdfPageFormat format) async =>
                                    pdf.save(),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _print(BuildContext context, List<DoorModel> doors) async {
    final selectable = doors.where((door) => door.qrId.isNotEmpty).toList();
    if (selectable.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No valid QR IDs to print')));
      return;
    }

    final images = <String, pw.ImageProvider>{};
    for (final door in selectable) {
      images[door.qrId] = await _generateQrImage(door.qrId);
    }

    await Printing.layoutPdf(
      name: 'SSC_Door_QR_Labels.pdf',
      onLayout: (PdfPageFormat format) async {
        final pdf = pw.Document();
        for (var start = 0; start < selectable.length; start += 8) {
          final batch = selectable.skip(start).take(8).toList();
          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(12 * PdfPageFormat.mm),
              build: (_) => pw.GridView(
                crossAxisCount: 2,
                childAspectRatio: 76 / 62,
                children: batch.map((door) {
                  return pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Image(
                        images[door.qrId]!,
                        width: 30 * PdfPageFormat.mm,
                        height: 30 * PdfPageFormat.mm,
                      ),
                      pw.SizedBox(height: 1 * PdfPageFormat.mm),
                      pw.Text(
                        formatQrDoorId(door),
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'QR ID: ${door.qrId}',
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        door.location.isEmpty ? 'Unnamed door' : door.location,
                        maxLines: 2,
                        style: const pw.TextStyle(fontSize: 7),
                        textAlign: pw.TextAlign.center,
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          );
        }
        return pdf.save();
      },
    );
  }

  Future<pw.ImageProvider> _generateQrImage(String data) async {
    final painter = QrPainter(
      data: data,
      version: QrVersions.auto,
      gapless: true,
    );

    final byteData = await painter.toImageData(2048);
    if (byteData == null) {
      throw StateError('Unable to generate QR image data for $data');
    }

    final bytes = Uint8List.view(
      byteData.buffer,
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return pw.MemoryImage(bytes);
  }
}

String formatQrDoorId(DoorModel door) {
  final doorId = door.doorId.trim();
  return 'Door ID: ${doorId.isEmpty ? '-' : doorId}';
}
