import 'package:flutter/material.dart';

class CsvDataView extends StatelessWidget {
  final List<List<dynamic>> csvData;
  final Function(int) onEdit;
  final Function(int) onDelete;

  const CsvDataView({
    super.key,
    required this.csvData,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return csvData.isEmpty
        ? const Center(child: Text('No data to display.'))
        : ListView.builder(
            itemCount: csvData.length,
            itemBuilder: (context, index) {
              final row = csvData[index];
              if (index == 0) {
                // Header row
                return ListTile(
                  title: Text(
                    row.join(' - '),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                );
              }
              // Data row
              return ListTile(
                title: Text(row.join(' - ')),
                trailing: index == 0
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => onEdit(index),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => onDelete(index),
                          ),
                        ],
                      ),
              );
            },
          );
  }
}
