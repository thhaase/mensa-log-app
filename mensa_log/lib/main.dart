import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import 'package:mensa_log/csv_data_view.dart';
import 'package:mensa_log/statistics_view.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mensa Log',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const MyHomePage(title: 'Mensa Log'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _selectedIndex = 0;
  List<List<dynamic>> _csvData = [];
  DateTime? _loggedTime;

  @override
  void initState() {
    super.initState();
    _loadCsvData();
  }

  Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/mensa_log.csv');
  }

  /// Reads and parses the CSV file, returning a list of lists.
  Future<List<List<dynamic>>> _readCsvData() async {
    try {
      final file = await _localFile;
      if (await file.exists()) {
        final input = await file.readAsString();
        if (input.isNotEmpty) {
          return const CsvToListConverter().convert(input);
        }
      }
    } catch (e) {
      // Silently ignore errors
    }
    return [];
  }

  /// Loads data from the CSV and updates the state.
  Future<void> _loadCsvData() async {
    final data = await _readCsvData();
    if (mounted) {
      setState(() {
        _csvData = data;
      });
    }
  }

  /// Adds a new timestamp to the CSV file.
  Future<void> _logLeavingTime() async {
    setState(() {
      _loggedTime = DateTime.now();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Time logged. Now select how full it was.')),
    );
  }

  Future<void> _logFullness(String fullness) async {
    if (_loggedTime == null) return;

    try {
      List<List<dynamic>> csvData = await _readCsvData();

      // Add header if the file is new/empty
      if (csvData.isEmpty) {
        csvData.add(['date', 'time', 'how-full']);
      }

      csvData.add([
        DateFormat('yyyy-MM-dd').format(_loggedTime!),
        DateFormat('HH:mm:ss').format(_loggedTime!),
        fullness,
      ]);

      final file = await _localFile;
      String csv = const ListToCsvConverter().convert(csvData);
      await file.writeAsString(csv);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fullness level logged!')),
      );

      setState(() {
        _loggedTime = null;
      });

      _loadCsvData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error logging fullness: $e')),
      );
    }
  }

  Future<void> _editRow(int index) async {
    final row = _csvData[index];
    final dateController = TextEditingController(text: row[0].toString());
    final timeController = TextEditingController(text: row[1].toString());
    final fullnessController = TextEditingController(text: row[2].toString());

    final bool? confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Entry'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: dateController,
              decoration: const InputDecoration(labelText: 'Date'),
            ),
            TextField(
              controller: timeController,
              decoration: const InputDecoration(labelText: 'Time'),
            ),
            TextField(
              controller: fullnessController,
              decoration: const InputDecoration(labelText: 'How Full'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        setState(() {
          _csvData[index] = [
            dateController.text,
            timeController.text,
            fullnessController.text,
          ];
        });
        final file = await _localFile;
        String csv = const ListToCsvConverter().convert(_csvData);
        await file.writeAsString(csv);
        _loadCsvData();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating entry: $e')),
        );
      }
    }
  }

  Future<void> _deleteRow(int index) async {
    final bool? confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Entry'),
        content: const Text('Are you sure you want to delete this entry?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        setState(() {
          _csvData.removeAt(index);
        });
        final file = await _localFile;
        String csv = const ListToCsvConverter().convert(_csvData);
        await file.writeAsString(csv);
        _loadCsvData();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting entry: $e')),
        );
      }
    }
  }

  /// Imports a CSV file from storage.
  Future<void> _importCsv() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      final sourcePath = result?.files.single.path;
      if (sourcePath == null || !mounted) return;

      final file = await _localFile;
      await File(sourcePath).copy(file.path);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV imported!')),
      );
      _loadCsvData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error importing CSV: $e')),
      );
    }
  }

  /// Exports the CSV file using the share dialog.
  Future<void> _exportCsv() async {
    try {
      final file = await _localFile;
      if (!await file.exists()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No data to export!')),
        );
        return;
      }

      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final newPath = '${(await getTemporaryDirectory()).path}/mensa_log_export_$timestamp.csv';
      final newFile = await file.copy(newPath);

      final xFile = XFile(newFile.path);


      await Share.shareXFiles(
        [xFile],
        text: 'Mensa Log Data',
        subject: 'Mensa Log Export $timestamp',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error exporting CSV: $e')),
      );
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (index == 1) {
      _loadCsvData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> widgetTitles = <String>[
      'Log Time',
      'Data View',
      'Statistics'
    ];
    final List<Widget> widgetOptions = <Widget>[
      Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ElevatedButton(
              onPressed: _loggedTime == null ? _logLeavingTime : null,
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 50, vertical: 20),
                textStyle: const TextStyle(fontSize: 20),
              ),
              child: const Text('Log Leaving Time'),
            ),
            const SizedBox(height: 20),
            Text(_loggedTime == null
                ? 'Press the button to log your leaving time.'
                : 'How full was it?'),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed:
                      _loggedTime != null ? () => _logFullness('Low') : null,
                  child: const Text('Low'),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed:
                      _loggedTime != null ? () => _logFullness('Medium') : null,
                  child: const Text('Medium'),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed:
                      _loggedTime != null ? () => _logFullness('High') : null,
                  child: const Text('High'),
                ),
              ],
            ),
          ],
        ),
      ),
      CsvDataView(
        csvData: _csvData,
        onEdit: (index) => _editRow(index),
        onDelete: (index) => _deleteRow(index),
      ),
      StatisticsView(csvData: _csvData),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widgetTitles.elementAt(_selectedIndex)),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(
                color: Colors.blue,
              ),
              child: Text('Mensa Log Menu'),
            ),
            ListTile(
              title: const Text('Import CSV'),
              onTap: _importCsv,
            ),
            ListTile(
              title: const Text('Export CSV'),
              onTap: _exportCsv,
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          // Log Time Page
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                ElevatedButton(
                  onPressed: _loggedTime == null ? _logLeavingTime : null,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 50, vertical: 20),
                    textStyle: const TextStyle(fontSize: 20),
                  ),
                  child: const Text('Log Leaving Time'),
                ),
                const SizedBox(height: 20),
                Text(_loggedTime == null
                    ? 'Press the button to log your leaving time.'
                    : 'How full was it?'),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: _loggedTime != null
                          ? () => _logFullness('Low')
                          : null,
                      child: const Text('Low'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _loggedTime != null
                          ? () => _logFullness('Medium')
                          : null,
                      child: const Text('Medium'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _loggedTime != null
                          ? () => _logFullness('High')
                          : null,
                      child: const Text('High'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Data View Page
          CsvDataView(
            csvData: _csvData,
            onEdit: (index) => _editRow(index),
            onDelete: (index) => _deleteRow(index),
          ),
          // Statistics Page
          StatisticsView(csvData: _csvData),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Log Time',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: 'View Data',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: 'Statistics',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.amber[800],
        onTap: _onItemTapped,
      ),
    );
  }
}
