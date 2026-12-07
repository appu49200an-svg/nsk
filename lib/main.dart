// Flutter PC Shortcut Widget (lib/main.dart)
// Connects to laptop_widget_host.py over Wi-Fi / Mobile Hotspot
// by scanning the QR code OR entering Host IP + 6-digit code.
//
// Add dependencies in E:\dev\pc_widget_app:
//   flutter pub add http mobile_scanner

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  runApp(const PcWidgetApp());
}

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
      home: const HomeGate(),
    );
  }
}

class HomeGate extends StatefulWidget {
  const HomeGate({super.key});

  @override
  State<HomeGate> createState() => _HomeGateState();
}

class _HomeGateState extends State<HomeGate> {
  String? _hostIp;
  int _port = 8090;
  String? _code;
  String _hostName = "PC";

  final _ipController = TextEditingController();
  final _codeController = TextEditingController();
  bool _isPairing = false;

  @override
  void dispose() {
    _ipController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _pairWithHost(String ip, int port, String code) async {
    setState(() => _isPairing = true);
    try {
      final res = await http
          .post(
            Uri.parse("http://$ip:$port/pair"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"code": code, "device": "Phone"}),
          )
          .timeout(const Duration(seconds: 5));

      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data["ok"] == true) {
        setState(() {
          _hostIp = ip;
          _port = port;
          _code = code;
          _hostName = (data["host"] ?? "PC").toString();
        });
      } else {
        _showMsg(data["message"] ?? "Pairing rejected");
      }
    } catch (e) {
      _showMsg("Could not reach $ip:$port — check same Wi-Fi/Hotspot");
    } finally {
      if (mounted) setState(() => _isPairing = false);
    }
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  Future<void> _openQrScanner() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (raw == null) return;
    try {
      final obj = jsonDecode(raw);
      final ip = obj["ip"]?.toString() ?? "";
      final port = int.tryParse(obj["port"]?.toString() ?? "8090") ?? 8090;
      final code = obj["code"]?.toString() ?? "";
      if (ip.isEmpty || code.isEmpty) {
        _showMsg("Invalid QR code");
        return;
      }
      await _pairWithHost(ip, port, code);
    } catch (_) {
      _showMsg("Unrecognized QR code");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hostIp != null && _code != null) {
      return WidgetDashboard(
        hostIp: _hostIp!,
        port: _port,
        code: _code!,
        hostName: _hostName,
        onDisconnect: () => setState(() {
          _hostIp = null;
          _code = null;
        }),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text("Link to Your PC"),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.qr_code_scanner, size: 64, color: Color(0xFF38BDF8)),
                const SizedBox(height: 12),
                const Text(
                  "Connect like WhatsApp Web",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Open the PC Shortcut Host app on your laptop, then scan its QR code or enter the IP and 6-digit code.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _isPairing ? null : _openQrScanner,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text("Scan QR Code"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 24),
                const Text("OR ENTER MANUALLY", textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                const SizedBox(height: 12),
                TextField(
                  controller: _ipController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: "Laptop IP (e.g. 192.168.1.15)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: "6-Digit Pairing Code",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _isPairing
                      ? null
                      : () {
                          final rawIp = _ipController.text.trim();
                          final parts = rawIp.split(":");
                          final ip = parts[0];
                          final port = parts.length > 1 ? (int.tryParse(parts[1]) ?? 8090) : 8090;
                          _pairWithHost(ip, port, _codeController.text.trim());
                        },
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: _isPairing
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text("Connect with Code"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Scan Laptop QR Code")),
      body: MobileScanner(
        onDetect: (BarcodeCapture capture) {
          if (_handled) return;
          for (final b in capture.barcodes) {
            final val = b.rawValue;
            if (val != null && val.isNotEmpty) {
              _handled = true;
              Navigator.of(context).pop(val);
              break;
            }
          }
        },
      ),
    );
  }
}

class WidgetDashboard extends StatelessWidget {
  final String hostIp;
  final int port;
  final String code;
  final String hostName;
  final VoidCallback onDisconnect;

  const WidgetDashboard({
    super.key,
    required this.hostIp,
    required this.port,
    required this.code,
    required this.hostName,
    required this.onDisconnect,
  });

  Future<void> _sendCommand(BuildContext context, String id) async {
    try {
      final res = await http
          .post(
            Uri.parse("http://$hostIp:$port/run"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"code": code, "id": id}),
          )
          .timeout(const Duration(seconds: 4));

      final data = jsonDecode(res.body);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(data["message"] ?? "Done"), duration: const Duration(seconds: 1)),
          );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Connection lost: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crossAxisCount = MediaQuery.of(context).size.width > 600 ? 4 : 3;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: Text("PC Widget • $hostName", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        actions: [
          TextButton.icon(
            onPressed: onDisconnect,
            icon: const Icon(Icons.link_off, color: Color(0xFF34D399)),
            label: const Text("Connected", style: TextStyle(color: Color(0xFF34D399))),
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
              onTap: () => _sendCommand(context, item.id),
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