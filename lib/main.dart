// Flutter BLE PC Shortcut Widget (lib/main.dart)
// Works on both Android (minSdk 21 / Android 5.0+) and iOS.
//
// Add to pubspec.yaml:
//   dependencies:
//     flutter_blue_plus: ^1.35.0

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

void main() {
  runApp(const PcWidgetApp());
}

// Must match ble_widget_server.py on Windows 11
const String kServiceUuid = "a07498ca-ad5b-474e-940d-16f1fbe7e8cd";
const String kCmdCharUuid = "51ff12bb-3ed8-46e5-b4f9-d64e2fec021b";
const String kStatusCharUuid = "51ff12bb-3ed8-46e5-b4f9-d64e2fec021c";

class ShortcutTile {
  final String id;
  final String label;
  final String sub;
  final IconData icon;
  final Color color;

  const ShortcutTile({
    required this.id,
    required this.label,
    required this.sub,
    required this.icon,
    required this.color,
  });
}

const List<ShortcutTile> kShortcuts = [
  ShortcutTile(id: "photoshop", label: "Photoshop", sub: "Launch App", icon: Icons.brush, color: Color(0xFF31A8FF)),
  ShortcutTile(id: "kali", label: "Kali WSL", sub: "Terminal", icon: Icons.terminal, color: Color(0xFF557C94)),
  ShortcutTile(id: "ollama", label: "Ollama", sub: "Start Server", icon: Icons.memory, color: Color(0xFFF59E0B)),
  ShortcutTile(id: "explorer", label: "Files", sub: "D: Drive", icon: Icons.folder, color: Color(0xFFEAB308)),
  ShortcutTile(id: "taskmgr", label: "Task Mgr", sub: "System", icon: Icons.bar_chart, color: Color(0xFF10B981)),
  ShortcutTile(id: "snip", label: "Screenshot", sub: "Snip Tool", icon: Icons.content_cut, color: Color(0xFFEC4899)),
  ShortcutTile(id: "vol_down", label: "Vol -", sub: "Audio", icon: Icons.volume_down, color: Color(0xFF6366F1)),
  ShortcutTile(id: "vol_mute", label: "Mute", sub: "Audio", icon: Icons.volume_off, color: Color(0xFFEF4444)),
  ShortcutTile(id: "vol_up", label: "Vol +", sub: "Audio", icon: Icons.volume_up, color: Color(0xFF6366F1)),
  ShortcutTile(id: "play_pause", label: "Play/Pause", sub: "Media", icon: Icons.play_arrow, color: Color(0xFF8B5CF6)),
  ShortcutTile(id: "next_track", label: "Next", sub: "Media", icon: Icons.skip_next, color: Color(0xFF8B5CF6)),
  ShortcutTile(id: "lock_pc", label: "Lock PC", sub: "Security", icon: Icons.lock, color: Color(0xFF64748B)),
];

class PcWidgetApp extends StatelessWidget {
  const PcWidgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PC Shortcut Widget',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F172A),
      ),
      home: const WidgetDashboard(),
    );
  }
}

class WidgetDashboard extends StatefulWidget {
  const WidgetDashboard({super.key});

  @override
  State<WidgetDashboard> createState() => _WidgetDashboardState();
}

class _WidgetDashboardState extends State<WidgetDashboard> {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _cmdChar;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<BluetoothConnectionState>? _connSub;

  bool _isScanning = false;
  bool _isConnected = false;
  String _statusText = "Disconnected";

  @override
  void dispose() {
    _scanSub?.cancel();
    _notifySub?.cancel();
    _connSub?.cancel();
    _device?.disconnect();
    super.dispose();
  }

  Future<void> _connectToPc() async {
    if (_isScanning) return;
    setState(() {
      _isScanning = true;
      _statusText = "Scanning BLE...";
    });

    try {
      await FlutterBluePlus.startScan(
        withServices: [Guid(kServiceUuid)],
        timeout: const Duration(seconds: 8),
      );

      _scanSub?.cancel();
      _scanSub = FlutterBluePlus.scanResults.listen((results) async {
        if (results.isEmpty) return;
        await FlutterBluePlus.stopScan();
        final target = results.first.device;
        await _setupDevice(target);
      });

      // Fallback if scan finishes with no match
      Future.delayed(const Duration(seconds: 8), () {
        if (mounted && !_isConnected) {
          setState(() {
            _isScanning = false;
            _statusText = "PC not found";
          });
        }
      });
    } catch (e) {
      setState(() {
        _isScanning = false;
        _statusText = "BLE Error";
      });
    }
  }

  Future<void> _setupDevice(BluetoothDevice device) async {
    _device = device;
    setState(() => _statusText = "Connecting...");

    await device.connect(license: License.free, timeout: const Duration(seconds: 10));

    _connSub?.cancel();
    _connSub = device.connectionState.listen((state) {
      if (!mounted) return;
      setState(() {
        _isConnected = state == BluetoothConnectionState.connected;
        _isScanning = false;
        _statusText = _isConnected ? "BLE Connected" : "Disconnected";
      });
    });

    final services = await device.discoverServices();
    for (final service in services) {
      if (service.uuid == Guid(kServiceUuid)) {
        for (final c in service.characteristics) {
          if (c.uuid == Guid(kCmdCharUuid)) {
            _cmdChar = c;
          } else if (c.uuid == Guid(kStatusCharUuid)) {
            await c.setNotifyValue(true);
            _notifySub?.cancel();
            _notifySub = c.lastValueStream.listen((value) {
              if (value.isEmpty || !mounted) return;
              final msg = utf8.decode(value, allowMalformed: true);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 1)));
            });
          }
        }
      }
    }
  }

  Future<void> _sendCommand(String id) async {
    if (_cmdChar == null || !_isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Not connected to PC via Bluetooth")),
      );
      return;
    }
    try {
      await _cmdChar!.write(utf8.encode(id), withoutResponse: false);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Send failed: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final crossAxisCount = MediaQuery.of(context).size.width > 600 ? 4 : 3;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text("PC Shortcut Widget", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          TextButton.icon(
            onPressed: _isConnected ? () => _device?.disconnect() : _connectToPc,
            icon: Icon(
              _isConnected ? Icons.bluetooth_connected : Icons.bluetooth_searching,
              color: _isConnected ? const Color(0xFF34D399) : const Color(0xFF38BDF8),
            ),
            label: Text(
              _statusText,
              style: TextStyle(
                color: _isConnected ? const Color(0xFF34D399) : const Color(0xFF38BDF8),
              ),
            ),
          ),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.25,
        ),
        itemCount: kShortcuts.length,
        itemBuilder: (context, index) {
          final item = kShortcuts[index];
          return Material(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _sendCommand(item.id),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Column(
                  children: [
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: item.color,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.icon, size: 30, color: item.color),
                          const SizedBox(height: 6),
                          Text(item.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          Text(item.sub, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}