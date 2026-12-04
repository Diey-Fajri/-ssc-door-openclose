import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'admin_config.dart';
import 'app_theme.dart';
import 'door_model.dart';
import 'reusable_widgets.dart';

class QrGeneratorPage extends StatefulWidget {
  const QrGeneratorPage({super.key});

  @override
  State<QrGeneratorPage> createState() => _QrGeneratorPageState();
}

class _QrGeneratorPageState extends State<QrGeneratorPage> {
  final _search = TextEditingController();
  String _filter = 'all';
  bool _includeInactive = false;
  final Set<String> _selected = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _isAuthorized =>
      AdminConfig.isAdminUid(FirebaseAuth.instance.currentUser?.uid ?? '');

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
          title: const Text('QR Code Generator',
              style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('doors').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Unable to load doors',
                  message: 'Check your connection and try again.');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final doors = snapshot.data!.docs.map(DoorModel.fromSnapshot).toList();
            final shown = doors.where((door) {
              if (!_includeInactive && !door.active) return false;
              final matchesType =
                  _filter == 'all' || door.effectiveLocationType == _filter;
              final query = _search.text.trim().toLowerCase();
              final matchesSearch = query.isEmpty ||
                  '${door.qrId} ${door.doorId} ${door.location} ${door.zone}'
                      .toLowerCase()
                      .contains(query);
              return matchesType && matchesSearch;
            }).toList()
              ..sort((a, b) => a.location.compareTo(b.location));

            final allShownSelected =
                shown.isNotEmpty && shown.every((door) => _selected.contains(door.documentId));
            final hyperCount = doors.where((door) => door.isHyper).length;
            final mallCount = doors.where((door) => door.isMall).length;

            return CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(children: [
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search QR ID, door ID, location or zone',
                        prefixIcon: Icon(Icons.search_rounded,
                            color: AppColors.muted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      for (final item in const ['all', 'mall', 'hyper'])
                        ChoiceChip(
                          label: Text(item == 'all'
                              ? 'All'
                              : item == 'mall'
                                  ? 'Mall'
                                  : 'Hyper'),
                          selected: _filter == item,
                          onSelected: (_) => setState(() => _filter = item),
                          selectedColor: AppColors.lavender,
                          backgroundColor:
                              Colors.white.withValues(alpha: 0.72),
                          side: BorderSide.none,
                          labelStyle: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _filter == item
                                  ? AppColors.navyDark
                                  : AppColors.muted),
                        ),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _includeInactive,
                          onChanged: (value) => setState(() {
                            _includeInactive = value ?? false;
                          }),
                          title: const Text('Include inactive',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      Text('Shown ${shown.length} • Mall $mallCount • Hyper $hyperCount',
                          style: const TextStyle(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w800)),
                    ]),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: shown.isEmpty
                              ? null
                              : () => setState(() {
                                    if (allShownSelected) {
                                      for (final door in shown) {
                                        _selected.remove(door.documentId);
                                      }
                                    } else {
                                      _selected.addAll(shown
                                          .map((door) => door.documentId));
                                    }
                                  }),
                          icon: Icon(allShownSelected
                              ? Icons.deselect_rounded
                              : Icons.select_all_rounded),
                          label: Text(allShownSelected
                              ? 'Clear shown'
                              : 'Select all'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: shown.isEmpty
                              ? null
                              : () => _print(context, shown),
                          icon: const Icon(Icons.print_rounded),
                          label: const Text('Print All'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _selected.isEmpty
                            ? null
                            : () {
                                final selectedDoors = shown
                                    .where((door) =>
                                        _selected.contains(door.documentId))
                                    .toList();
                                if (selectedDoors.isEmpty) {
                                  final remaining = doors
                                      .where((door) =>
                                          _selected.contains(door.documentId))
                                      .toList();
                                  _print(context, remaining);
                                } else {
                                  _print(context, selectedDoors);
                                }
                              },
                        icon: const Icon(Icons.print_outlined),
                        label: Text('Print Selected (${_selected.length})'),
                      ),
                    ),
                  ]),
                ),
              ),
              if (shown.isEmpty)
                const SliverFillRemaining(
                  child: EmptyState(
                      icon: Icons.qr_code_2_rounded,
                      title: 'No QR codes found',
                      message: 'Try changing filters or include inactive doors.'),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList.separated(
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) {
                      final door = shown[index];
                      final selected = _selected.contains(door.documentId);
                      return GlassCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Checkbox(
                            value: selected,
                            onChanged: (_) => setState(() {
                              if (selected) {
                                _selected.remove(door.documentId);
                              } else {
                                _selected.add(door.documentId);
                              }
                            }),
                          ),
                          Container(
                            width: 112,
                            height: 112,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14)),
                            child: door.qrId.isEmpty
                                ? const Icon(Icons.qr_code_2_rounded,
                                    size: 60, color: AppColors.muted)
                                : QrImageView(
                                    data: door.qrId,
                                    version: QrVersions.auto,
                                    gapless: false,
                                    errorCorrectionLevel:
                                        QrErrorCorrectLevel.H,
                                    eyeStyle: const QrEyeStyle(
                                        eyeShape: QrEyeShape.square,
                                        color: Colors.black),
                                    dataModuleStyle:
                                        const QrDataModuleStyle(
                                            dataModuleShape:
                                                QrDataModuleShape.square,
                                            color: Colors.black),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(door.location.isEmpty
                                      ? 'Unnamed door'
                                      : door.location,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.text)),
                                  const SizedBox(height: 6),
                                  Text('QR ID: ${door.qrId}',
                                      style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12)),
                                  const SizedBox(height: 4),
                                  Text('Door ID: ${door.doorId}',
                                      style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12)),
                                  const SizedBox(height: 4),
                                  Text(
                                      'Zone: ${door.zone.isEmpty ? '-' : door.zone}',
                                      style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12)),
                                  const SizedBox(height: 7),
                                  StatusBadge(
                                      status:
                                          door.active ? 'Active' : 'Inactive',
                                      compact: true),
                                ]),
                          ),
                        ]),
                      );
                    },
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }

  Future<void> _print(BuildContext context, List<DoorModel> doors) async {
    final selectable = doors.where((door) => door.qrId.isNotEmpty).toList();
    if (selectable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid QR IDs to print')));
      return;
    }

    await Printing.layoutPdf(
      name: 'SSC Door QR Labels.pdf',
      onLayout: (format) async {
        final pdf = pw.Document();
        const labelsPerPage = 8;
        const qrSize = 30.0 * PdfPageFormat.mm;

        for (var start = 0; start < selectable.length; start += labelsPerPage) {
          final batch = selectable.skip(start).take(labelsPerPage).toList();
          pdf.addPage(pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(12 * PdfPageFormat.mm),
            build: (_) => pw.GridView(
              crossAxisCount: 2,
              childAspectRatio: 76 / 62,
              mainAxisSpacing: 4 * PdfPageFormat.mm,
              crossAxisSpacing: 6 * PdfPageFormat.mm,
              children: batch
                  .map((door) => pw.Container(
                        padding: const pw.EdgeInsets.all(3 * PdfPageFormat.mm),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.grey400),
                          borderRadius: pw.BorderRadius.circular(2 * PdfPageFormat.mm),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          children: [
                            pw.Container(
                              width: qrSize,
                              height: qrSize,
                              color: PdfColors.white,
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: door.qrId,
                                width: qrSize,
                                height: qrSize,
                                drawText: false,
                                color: PdfColors.black,
                                backgroundColor: PdfColors.white,
                              ),
                            ),
                            pw.SizedBox(height: 1.5 * PdfPageFormat.mm),
                            pw.Text('QR ID: ${door.qrId}', maxLines: 1, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                            pw.SizedBox(height: 0.5 * PdfPageFormat.mm),
                            pw.Text('Door ID: ${door.doorId}', maxLines: 1, style: const pw.TextStyle(fontSize: 7.5)),
                            pw.SizedBox(height: 0.5 * PdfPageFormat.mm),
                            pw.Text(door.location.isEmpty ? 'Unnamed door' : door.location, maxLines: 2, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 7.5)),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ));
        }
        return pdf.save();
      },
    );
  }
}
