import 'package:flutter/material.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import 'fuzzy_logic.dart';

class DataTableScreen extends StatelessWidget {
  final List<String> sessionData;
  final int sessionIndex;

  const DataTableScreen({
    super.key,
    required this.sessionData,
    required this.sessionIndex,
  });

  Future<void> _exportToExcel(BuildContext context) async {
    var status = await Permission.manageExternalStorage.status;
    if (!status.isGranted) {
      status = await Permission.manageExternalStorage.request();
    }

    if (status.isGranted) {
      final excel = Excel.createExcel();
      final String sheetName = "Sesi #${sessionIndex + 1}";
      final Sheet sheetObject = excel[sheetName];

      sheetObject.appendRow([
        TextCellValue('No.'),
        TextCellValue('Tekanan'),
        TextCellValue('Kemiringan'),
        TextCellValue('Bergerak'),
        TextCellValue('Status Penggunaan Helm'), // Hanya satu kolom status
      ]);

      for (int i = 0; i < sessionData.length; i++) {
        final dataPoint = sessionData[i];
        final parts = dataPoint.split('|');
        final pressure = parts.isNotEmpty ? parts[0] : 'N/A';
        final tilt = parts.length > 1 ? parts[1] : 'N/A';
        final isMoving = parts.length > 2
            ? (parts[2] == 'true' ? 'Ya' : 'Tidak')
            : 'N/A';
        final String status = FuzzyLogic.getHelmetStatus(pressure, tilt);

        sheetObject.appendRow([
          IntCellValue(i + 1),
          TextCellValue(pressure),
          TextCellValue(tilt),
          TextCellValue(isMoving),
          TextCellValue(status), // Hanya status penggunaan helm
        ]);
      }

      const String downloadsPath = '/storage/emulated/0/Download';
      final String filePath =
          '$downloadsPath/rekaman_sesi_${sessionIndex + 1}.xlsx';
      final fileBytes = excel.save();

      if (fileBytes != null) {
        File(filePath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(fileBytes);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File disimpan di folder Downloads: $filePath'),
            ),
          );
        }
      }
    } else {
      // Handle permission denied
    }
  }

  @override
  Widget build(BuildContext context) {
    print(
      'Building DataTableScreen with ${sessionData.length} rows',
    ); // Debug log
    return Scaffold(
      appBar: AppBar(
        title: Text("Detail Rekaman #${sessionIndex + 1}"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: "Download Sesi Ini",
            onPressed: () => _exportToExcel(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 20.0,
            columns: const <DataColumn>[
              DataColumn(
                label: Text(
                  'No.',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  'Tekanan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  'Kemiringan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  'Bergerak',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  'Status Penggunaan Helm',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
            rows: List<DataRow>.generate(sessionData.length, (index) {
              print(
                'Generating row $index: ${sessionData[index]}',
              ); // Debug log
              final dataPoint = sessionData[index];
              final parts = dataPoint.split('|');
              final pressure = parts.isNotEmpty ? parts[0] : '0';
              final tilt = parts.length > 1 ? parts[1] : '0.0';
              final isMoving = parts.length > 2
                  ? (parts[2] == 'true' ? 'Ya' : 'Tidak')
                  : 'N/A';
              final String status = FuzzyLogic.getHelmetStatus(pressure, tilt);
              final Color statusColor = FuzzyLogic.getStatusColor(status);

              return DataRow(
                cells: <DataCell>[
                  DataCell(Text('${index + 1}')),
                  DataCell(Text("$pressure Pa")),
                  DataCell(Text("$tilt °")),
                  DataCell(Text(isMoving)),
                  DataCell(
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          status,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}
