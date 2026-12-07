import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

void main() {
  runApp(const PcWidgetApp());
}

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
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<BluetoothConnectionState>? _connSub;

  bool _isConnected = false;
  String _statusText = "Connect";

  @override
  void dispose() {
    _notifySub?.cancel();
    _connSub?.cancel();
    _device?.disconnect();
    super.dispose();
  }

  Future<void> _openDevicePicker() async {
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));

    if (!mounted) return;
    final selected = await showModalBottomSheet<BluetoothDevice>(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StreamBuilder<List<ScanResult>>(
          stream: FlutterBluePlus.scanResults,
          initialData: const [],
          builder: (ctx, snap) {
            final results = (snap.data ?? [])
                .where((r) =>
                    r.device.platformName.isNotEmpty ||
                    r.advertisementData.advName.isNotEmpty)
                .toList()
              ..sort((a, b) => b.rssi.compareTo(a.rssi));

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Select Your Windows PC",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "Tap your laptop name (e.g. DESKTOP-LDR1L4S or PC-Widget-BLE):",
                      style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    ),
                    const SizedBox(height: 12),
                    if (results.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: results.length,
                          itemBuilder: (_, i) {
                            final r = results[i];
                            final name = r.advertisementData.advName.isNotEmpty
                                ? r.advertisementData.advName
                                : r.device.platformName;
                            return ListTile(
                              leading: const Icon(Icons.laptop_windows, color: Color(0xFF38BDF8)),
                              title: Text(name),
                              subtitle: Text("RSSI: ${r.rssi} dBm"),
                              onTap: () => Navigator.of(ctx).pop(r.device),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    await FlutterBluePlus.stopScan();
    if (selected != null) {
      await _setupDevice(selected);
    }
  }

  Future<void> _setupDevice(BluetoothDevice device) async {
    _device = device;
    setState(() => _statusText = "Connecting...");

    try {
      await device.connect(license: License.free, timeout: const Duration(seconds: 12));

      _connSub?.cancel();
      _connSub = device.connectionState.listen((state) {
        if (!mounted) return;
        setState(() {
          _isConnected = state == BluetoothConnectionState.connected;
          _statusText = _isConnected ? "BLE Connected" : "Connect";
        });
      });

      final services = await device.discoverServices();
      bool foundService = false;
      for (final service in services) {
        if (service.uuid == Guid(kServiceUuid)) {
          foundService = true;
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

      if (!foundService && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Connected, but PC-Widget service not found. Is ble_server.py running?")),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isConnected = false;
          _statusText = "Connect";
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Connection failed: $e")),
        );
      }
    }
  }

  Future<void> _sendCommand(String id) async {
    if (_cmdChar == null || !_isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Tap 'Connect' in the top-right first")),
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
            onPressed: _isConnected ? () => _device?.disconnect() : _openDevicePicker,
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