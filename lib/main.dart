import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'sessions_list_screen.dart';
import 'fuzzy_logic.dart';

// Konstanta BLE untuk koneksi
const String serviceUuid = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
const String characteristicUuid = "beb5483e-36e1-4688-b7f5-ea07361b26a8";
const String targetDeviceName = "ESP1_Helm";

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Helm Sensor Monitor',
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: true),
      home: const SensorScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class SensorScreen extends StatefulWidget {
  const SensorScreen({super.key});

  @override
  State<SensorScreen> createState() => _SensorScreenState();
}

class _SensorScreenState extends State<SensorScreen> {
  BluetoothDevice? _targetDevice;
  BluetoothCharacteristic? _dataCharacteristic;
  StreamSubscription? _connectionStateSubscription;
  StreamSubscription? _valueSubscription;

  String _status = "Mencari perangkat...";
  String _pressure = "--";
  String _tilt = "--";
  String _helmetStatus = "Menunggu Data";
  bool _isHelmetMoving = false;

  bool _isCollecting = false;
  final List<String> _currentSessionData = [];
  final List<Map<String, dynamic>> _allSessions = [];

  @override
  void initState() {
    super.initState();
    _loadSessionsFromLocal();
    _requestPermissionsAndScan();
  }

  @override
  void dispose() {
    _connectionStateSubscription?.cancel();
    _valueSubscription?.cancel();
    _targetDevice?.disconnect();
    super.dispose();
  }

  Future<void> _loadSessionsFromLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final String? sessionsJson = prefs.getString('all_sessions');
    if (sessionsJson != null) {
      final List<dynamic> decodedList = jsonDecode(sessionsJson);
      if (mounted) {
        setState(() {
          _allSessions.clear();
          _allSessions.addAll(
            decodedList.map((item) => Map<String, dynamic>.from(item)),
          );
        });
      }
    }
  }

  Future<void> _saveSessionsToLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final String sessionsJson = jsonEncode(_allSessions);
    await prefs.setString('all_sessions', sessionsJson);
  }

  void _deleteSession(int index) {
    if (mounted) {
      setState(() {
        _allSessions.removeAt(index);
        _saveSessionsToLocal();
      });
    }
  }

  void _renameSession(int index, String newName) {
    if (mounted) {
      setState(() {
        _allSessions[index]['name'] = newName;
        _saveSessionsToLocal();
      });
    }
  }

  void _viewAllSessions() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SessionsListScreen(
          allSessions: _allSessions,
          onDelete: _deleteSession,
          onRename: _renameSession,
        ),
      ),
    );
  }

  Future<void> _requestPermissionsAndScan() async {
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    if (statuses[Permission.bluetoothScan]!.isGranted &&
        statuses[Permission.bluetoothConnect]!.isGranted) {
      _startScan();
    } else {
      setState(() => _status = "Izin diperlukan untuk melanjutkan.");
    }
  }

  void _startScan() {
    if (mounted) {
      setState(() {
        _status = "Memindai perangkat...";
        _pressure = "--";
        _tilt = "--";
        _helmetStatus = "Menunggu Data";
        _isHelmetMoving = false;
      });
    }
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
    FlutterBluePlus.scanResults.listen((results) {
      for (ScanResult r in results) {
        if (r.device.platformName == targetDeviceName) {
          FlutterBluePlus.stopScan();
          _targetDevice = r.device;
          _connectToDevice();
          break;
        }
      }
    });
  }

  void _connectToDevice() async {
    if (_targetDevice == null) return;
    setState(() => _status = "Menghubungkan...");

    _connectionStateSubscription = _targetDevice!.connectionState.listen((
      state,
    ) {
      if (state == BluetoothConnectionState.disconnected) {
        if (mounted) {
          setState(() {
            _status = "Koneksi terputus, mencoba lagi...";
            _dataCharacteristic = null;
          });
          Future.delayed(const Duration(seconds: 2), _startScan);
        }
      }
    });

    try {
      await _targetDevice!.connect();
      if (mounted) _discoverServices();
    } catch (e) {
      // Handle connection error
    }
  }

  void _discoverServices() async {
    if (_targetDevice == null) return;
    setState(() => _status = "Mencari layanan...");
    List<BluetoothService> services = await _targetDevice!.discoverServices();
    for (var s in services) {
      if (s.uuid.toString() == serviceUuid) {
        for (var c in s.characteristics) {
          if (c.uuid.toString() == characteristicUuid) {
            _dataCharacteristic = c;
            await c.setNotifyValue(true);
            _valueSubscription = c.onValueReceived.listen((value) {
              String data = utf8.decode(value);
              final parts = data.split('|');
              // Sekarang kita mengharapkan 3 bagian data
              if (parts.length >= 3) {
                if (mounted) {
                  setState(() {
                    _pressure = parts[0];
                    _tilt = parts[1];
                    _isHelmetMoving = parts[2] == '1'; // 1 = true, 0 = false
                    _helmetStatus = FuzzyLogic.getHelmetStatus(
                      _pressure,
                      _tilt,
                    );

                    if (_isCollecting) {
                      _currentSessionData.add(data);
                    }
                  });
                }
              }
            });
            setState(() => _status = "Terhubung");
          }
        }
      }
    }
  }

  void _startCollecting() {
    setState(() {
      _isCollecting = true;
      _currentSessionData.clear();
    });
  }

  void _saveSession() {
    if (!mounted) return;
    setState(() {
      _isCollecting = false;
      if (_currentSessionData.isNotEmpty) {
        final newSession = {
          'name': 'Rekaman Sesi #${_allSessions.length + 1}',
          'timestamp': DateTime.now().toIso8601String(),
          'data': List<String>.from(_currentSessionData),
        };
        _allSessions.add(newSession);
        _saveSessionsToLocal();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Sesi rekaman #${_allSessions.length} berhasil disimpan.",
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
      _currentSessionData.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color statusColor = FuzzyLogic.getStatusColor(_helmetStatus);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Helm Sensor Monitor"),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: "Lihat Semua Rekaman",
            onPressed: _allSessions.isNotEmpty ? _viewAllSessions : null,
          ),
        ],
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(_status, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 20),
              Card(
                color: statusColor,
                margin: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _helmetStatus,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildSensorDisplay("Tekanan", "$_pressure Pa"),
              _buildSensorDisplay("Kemiringan", "$_tilt °"),
              _buildSensorDisplay(
                "Status Gerak",
                _isHelmetMoving ? "Bergerak" : "Diam",
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (_isCollecting)
                    ElevatedButton.icon(
                      onPressed: _saveSession,
                      icon: const Icon(Icons.stop_circle),
                      label: const Text("Hentikan & Simpan"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    )
                  else
                    ElevatedButton.icon(
                      // Tombol rekam hanya aktif jika sudah terhubung
                      onPressed: _dataCharacteristic != null
                          ? _startCollecting
                          : null,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text("Mulai Rekaman Baru"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                ],
              ),
              if (_isCollecting)
                Padding(
                  padding: const EdgeInsets.only(top: 20.0),
                  child: Text("${_currentSessionData.length} data direkam..."),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSensorDisplay(String title, String value) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontSize: 18)),
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
