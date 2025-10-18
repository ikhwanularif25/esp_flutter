import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import 'data_table_screen.dart';
import 'fuzzy_logic.dart';

class SessionsListScreen extends StatefulWidget {
  final List<Map<String, dynamic>> allSessions;
  final Function(int) onDelete;
  final Function(int, String) onRename;

  const SessionsListScreen({
    super.key,
    required this.allSessions,
    required this.onDelete,
    required this.onRename,
  });

  @override
  State<SessionsListScreen> createState() => _SessionsListScreenState();
}

class _SessionsListScreenState extends State<SessionsListScreen> {
  Future<void> _exportAllSessionsToExcel() async {
    var status = await Permission.manageExternalStorage.status;
    if (!status.isGranted) {
      status = await Permission.manageExternalStorage.request();
    }

    if (status.isGranted) {
      final excel = Excel.createExcel();
      excel.delete('Sheet1');

      for (int i = 0; i < widget.allSessions.length; i++) {
        final session = widget.allSessions[i];
        final String sheetName =
            session['name']?.replaceAll(RegExp(r'[\\/*?:"<>|]'), "") ??
            "Sesi ${i + 1}";
        final List<String> sessionData = List<String>.from(session['data']);
        final Sheet sheetObject = excel[sheetName];

        sheetObject.appendRow([
          TextCellValue('No.'),
          TextCellValue('Tekanan'),
          TextCellValue('Kemiringan'),
          TextCellValue('Bergerak'),
          TextCellValue('Keterangan'),
        ]);

        for (int j = 0; j < sessionData.length; j++) {
          final dataPoint = sessionData[j];
          final parts = dataPoint.split('|');
          final pressure = parts.isNotEmpty ? parts[0] : 'N/A';
          final tilt = parts.length > 1 ? parts[1] : 'N/A';
          final isMoving = parts.length > 2
              ? (parts[2] == 'true' ? 'Ya' : 'Tidak')
              : 'N/A';
          final String status = FuzzyLogic.getHelmetStatus(pressure, tilt);

          sheetObject.appendRow([
            IntCellValue(j + 1),
            TextCellValue(pressure),
            TextCellValue(tilt),
            TextCellValue(isMoving),
            TextCellValue(status),
          ]);
        }
      }

      const String downloadsPath = '/storage/emulated/0/Download';
      final String filePath = '$downloadsPath/semua_rekaman_data.xlsx';
      final fileBytes = excel.save();

      if (fileBytes != null) {
        File(filePath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(fileBytes);
        if (mounted) {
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

  void _showRenameDialog(BuildContext context, int index) {
    final TextEditingController controller = TextEditingController();
    controller.text = widget.allSessions[index]['name'] ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Ganti Nama Sesi"),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: "Masukkan nama baru"),
        ),
        actions: [
          TextButton(
            child: const Text("Batal"),
            onPressed: () => Navigator.of(context).pop(),
          ),
          TextButton(
            child: const Text("Simpan"),
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                widget.onRename(index, controller.text.trim());
              }
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmationDialog(BuildContext context, int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Konfirmasi Hapus"),
        content: const Text("Yakin ingin menghapus sesi rekaman ini?"),
        actions: [
          TextButton(
            child: const Text("Batal"),
            onPressed: () => Navigator.of(context).pop(),
          ),
          TextButton(
            child: const Text("Hapus", style: TextStyle(color: Colors.red)),
            onPressed: () {
              widget.onDelete(index);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Daftar Sesi Rekaman"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download),
            tooltip: "Download Semua Sesi",
            onPressed: widget.allSessions.isNotEmpty
                ? _exportAllSessionsToExcel
                : null,
          ),
        ],
      ),
      body: widget.allSessions.isEmpty
          ? const Center(child: Text("Belum ada rekaman yang disimpan."))
          : ListView.builder(
              itemCount: widget.allSessions.length,
              itemBuilder: (context, index) {
                final session = widget.allSessions[index];
                final String name =
                    session['name'] ?? "Rekaman Sesi #${index + 1}";
                final DateTime timestamp = DateTime.parse(session['timestamp']);
                final List<String> sessionData = List<String>.from(
                  session['data'],
                );
                final String formattedDate = DateFormat(
                  'd MMM yyyy, HH:mm',
                ).format(timestamp);

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(child: Text("${index + 1}")),
                    title: Text(name),
                    subtitle: Text(
                      "$formattedDate\n${sessionData.length} data point",
                    ),
                    isThreeLine: true,
                    onTap: () {
                      print(
                        'Navigating to DataTableScreen with data: $sessionData',
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DataTableScreen(
                            sessionData: sessionData,
                            sessionIndex: index,
                          ),
                        ),
                      );
                    },
                    trailing: PopupMenuButton(
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'rename',
                          child: Text("Ganti Nama"),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            "Hapus",
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                      onSelected: (value) {
                        if (value == 'rename') {
                          _showRenameDialog(context, index);
                        } else if (value == 'delete') {
                          _showDeleteConfirmationDialog(context, index);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
