// File: lib/data_view_screen.dart
import 'package:flutter/material.dart';

class DataViewScreen extends StatelessWidget {
  final List<String> collectedData;

  const DataViewScreen({super.key, required this.collectedData});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Data Rekaman (${collectedData.length} item)"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: collectedData.isEmpty
          ? const Center(child: Text("Tidak ada data yang direkam."))
          : ListView.builder(
              itemCount: collectedData.length,
              itemBuilder: (context, index) {
                // Perbaikan di sini untuk mem-parsing format data yang baru
                final parts = collectedData[index].split('|');
                final pressure = parts.isNotEmpty ? parts[0] : "N/A";
                final tilt = parts.length > 1 ? parts[1] : "N/A";
                final isMoving = parts.length > 2
                    ? (parts[2] == 'true' ? 'Bergerak' : 'Diam')
                    : 'N/A';

                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(child: Text("${index + 1}")),
                    title: Text("Tekanan: $pressure Pa | Kemiringan: $tilt °"),
                    subtitle: Text("Status Gerak: $isMoving"),
                  ),
                );
              },
            ),
    );
  }
}
