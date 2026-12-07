// Flutter iPhone 12 mini Cyber-HUD Widget & Remote Input App (lib/main.dart)
// Dependencies in pubspec.yaml:
//   flutter pub add http

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const CyberWidgetApp());
}

const Color kBgObsidian = Color(0xFF060B14);
const Color kSurfaceTile = Color(0xFF0D1726);
const Color kCyan = Color(0xFF00F0FF);
const Color kAmber = Color(0xFFFF9E00);
const Color kTextDim = Color(0xFF7D93B2);

const String kDefaultHost = "192.168.100.105:8090";

IconData mapIcon(String name) {
  switch (name) {
    case "brush":
      return Icons.brush;
    case "terminal":
      return Icons.terminal;
    case "memory":
      return Icons.memory;
    case "folder":
      return Icons.folder_open;
    case "bar_chart":
      return Icons.bar_chart;
    case "content_cut":
      return Icons.content_cut;
    case "lock":
      return Icons.lock_outline;
    case "public":
      return Icons.public;
    case "description":
      return Icons.description_outlined;
    case "play_arrow":
      return Icons.play_arrow;
    case "code":
      return Icons.code;
    case "apps":
    default:
      return Icons.bolt;
  }
}

class ShortcutItem {
  final String id;
  final String label;
  final IconData icon;
  final Color accent;
  final String type;

  ShortcutItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.accent,
    required this.type,
  });

  factory ShortcutItem.fromJson(Map<String, dynamic> j) {
    final isAmber = (j["color"] ?? "cyan").toString().toLowerCase() == "amber";
    return ShortcutItem(
      id: j["id"].toString(),
      label: (j["label"] ?? j["id"]).toString(),
      icon: mapIcon((j["icon"] ?? "apps").toString()),
      accent: isAmber ? kAmber : kCyan,
      type: (j["type"] ?? "app").toString(),
    );
  }
}

class CyberWidgetApp extends StatelessWidget {
  const CyberWidgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PC Cyber-HUD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: kBgObsidian,
        colorScheme: const ColorScheme.dark(
          primary: kCyan,
          secondary: kAmber,
          surface: kSurfaceTile,
        ),
      ),
      home: const HudDashboardScreen(),
    );
  }
}

class HudDashboardScreen extends StatefulWidget {
  const HudDashboardScreen({super.key});

  @override
  State<HudDashboardScreen> createState() => _HudDashboardScreenState();
}

class _HudDashboardScreenState extends State<HudDashboardScreen> {
  String _host = kDefaultHost;
  bool _online = false;
  bool _loading = true;
  List<ShortcutItem> _shortcuts = [];

  @override
  void initState() {
    super.initState();
    _fetchShortcuts();
  }

  String get _baseUrl => _host.startsWith("http") ? _host : "http://$_host";

  Future<void> _fetchShortcuts() async {
    setState(() => _loading = true);
    try {
      final res = await http
          .get(Uri.parse("$_baseUrl/shortcuts"))
          .timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final list = (data["shortcuts"] as List? ?? [])
            .map((e) => ShortcutItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (mounted) {
          setState(() {
            _shortcuts = list;
            _online = true;
            _loading = false;
          });
        }
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _online = false;
        _loading = false;
      });
    }
  }

  Future<void> _runShortcut(ShortcutItem item) async {
    HapticFeedback.lightImpact();
    try {
      final res = await http
          .post(
            Uri.parse("$_baseUrl/run"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"id": item.id}),
          )
          .timeout(const Duration(seconds: 4));
      final data = jsonDecode(res.body);
      _showToast(data["message"]?.toString() ?? "Executed ${item.label}", ok: res.statusCode == 200);
    } catch (_) {
      setState(() => _online = false);
      _showToast("Host offline: $_host", ok: false);
    }
  }

  void _showToast(String msg, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: ok ? kSurfaceTile : const Color(0xFF3B0D14),
          content: Text(msg, style: TextStyle(color: ok ? kCyan : const Color(0xFFFF6B6B), fontSize: 12)),
          duration: const Duration(milliseconds: 1100),
        ),
      );
  }

  Future<void> _editHostDialog() async {
    final ctrl = TextEditingController(text: _host);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurfaceTile,
        title: const Text("PC HOST ADDRESS", style: TextStyle(color: kCyan, fontSize: 15, letterSpacing: 1)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "192.168.100.105:8090",
            enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF1E3A5F))),
            focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: kCyan)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL", style: TextStyle(color: kTextDim))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kCyan, foregroundColor: kBgObsidian),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text("SAVE"),
          ),
        ],
      ),
    );
    if (updated != null && updated.isNotEmpty) {
      setState(() => _host = updated);
      await _fetchShortcuts();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Compact Cyber-HUD Header
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: kSurfaceTile,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: (_online ? kCyan : kAmber).withOpacity(0.45)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _online ? const Color(0xFF00FF9C) : const Color(0xFFFF4D4D),
                      boxShadow: [
                        BoxShadow(
                          color: (_online ? const Color(0xFF00FF9C) : const Color(0xFFFF4D4D)).withOpacity(0.7),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: _editHostDialog,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "CYBER-HUD // PC LINK",
                            style: TextStyle(color: kCyan, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1),
                          ),
                          Text(
                            _host,
                            style: const TextStyle(color: kTextDim, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _editHostDialog,
                    icon: const Icon(Icons.settings_ethernet, color: kTextDim, size: 18),
                    tooltip: "Change Host IP",
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _fetchShortcuts,
                    icon: const Icon(Icons.refresh, color: kCyan, size: 20),
                    tooltip: "Refresh Shortcuts",
                  ),
                ],
              ),
            ),

            // Dynamic Shortcut Grid
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: kCyan))
                  : _shortcuts.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.wifi_off, color: kAmber, size: 42),
                              const SizedBox(height: 10),
                              Text(
                                _online ? "No shortcuts found" : "Cannot reach $_host",
                                style: const TextStyle(color: kTextDim, fontSize: 13),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _fetchShortcuts,
                                icon: const Icon(Icons.refresh, color: kCyan, size: 16),
                                label: const Text("RETRY", style: TextStyle(color: kCyan)),
                                style: OutlinedButton.styleFrom(side: const BorderSide(color: kCyan)),
                              ),
                            ],
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            childAspectRatio: 1.02,
                          ),
                          itemCount: _shortcuts.length,
                          itemBuilder: (context, index) {
                            final item = _shortcuts[index];
                            return Material(
                              color: kSurfaceTile,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _runShortcut(item),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: item.accent.withOpacity(0.35), width: 1),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(item.icon, color: item.accent, size: 26),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.label,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          height: 1.15,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),

            // Prominent Keyboard & Mouse Button
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RemoteInputScreen(baseUrl: _baseUrl),
                      ),
                    );
                  },
                  icon: const Icon(Icons.touch_app, size: 20),
                  label: const Text(
                    "KEYBOARD & MOUSE",
                    style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kCyan,
                    foregroundColor: kBgObsidian,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RemoteInputScreen extends StatefulWidget {
  final String baseUrl;
  const RemoteInputScreen({super.key, required this.baseUrl});

  @override
  State<RemoteInputScreen> createState() => _RemoteInputScreenState();
}

class _RemoteInputScreenState extends State<RemoteInputScreen> {
  final TextEditingController _textCtrl = TextEditingController();
  double _accumDx = 0;
  double _accumDy = 0;
  DateTime _lastSend = DateTime.fromMillisecondsSinceEpoch(0);
  static const double _sensitivity = 1.65;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _postJson(String path, Map<String, dynamic> payload) async {
    try {
      await http
          .post(
            Uri.parse("${widget.baseUrl}$path"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  void _onPanUpdate(DragUpdateDetails d) {
    _accumDx += d.delta.dx * _sensitivity;
    _accumDy += d.delta.dy * _sensitivity;

    final now = DateTime.now();
    if (now.difference(_lastSend).inMilliseconds >= 30) {
      final dx = _accumDx.round();
      final dy = _accumDy.round();
      if (dx != 0 || dy != 0) {
        _accumDx -= dx;
        _accumDy -= dy;
        _lastSend = now;
        _postJson("/input/move", {"dx": dx, "dy": dy});
      }
    }
  }

  void _sendText() {
    final txt = _textCtrl.text;
    if (txt.isEmpty) return;
    HapticFeedback.lightImpact();
    _postJson("/input/key", {"text": txt});
    _textCtrl.clear();
  }

  void _sendKey(String key) {
    HapticFeedback.lightImpact();
    _postJson("/input/key", {"key": key});
  }

  void _click(String btn) {
    HapticFeedback.mediumImpact();
    _postJson("/input/click", {"button": btn});
  }

  @override
  Widget build(BuildContext context) {
    const quickKeys = [
      "Enter",
      "Backspace",
      "Space",
      "Esc",
      "Tab",
      "Ctrl+C",
      "Alt+Tab",
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kSurfaceTile,
        foregroundColor: kCyan,
        title: const Text("REMOTE INPUT", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              // Touch Trackpad Area
              Expanded(
                child: GestureDetector(
                  onPanUpdate: _onPanUpdate,
                  onTap: () => _click("left"),
                  onDoubleTap: () => _click("double"),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: kSurfaceTile,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kCyan.withOpacity(0.45)),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.ads_click, color: kCyan, size: 32),
                        SizedBox(height: 8),
                        Text(
                          "TOUCH TRACKPAD",
                          style: TextStyle(color: kCyan, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2),
                        ),
                        SizedBox(height: 4),
                        Text(
                          "Drag to move • Tap = Click • Double-tap = Double Click",
                          style: TextStyle(color: kTextDim, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Thumb-Friendly Left & Right Click Buttons
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () => _click("left"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kSurfaceTile,
                          foregroundColor: kCyan,
                          side: BorderSide(color: kCyan.withOpacity(0.6)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text("LEFT CLICK", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () => _click("right"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kSurfaceTile,
                          foregroundColor: kAmber,
                          side: BorderSide(color: kAmber.withOpacity(0.6)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text("RIGHT CLICK", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Quick Special Keys
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: quickKeys.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final k = quickKeys[i];
                    final isCombo = k.contains("+");
                    return ActionChip(
                      backgroundColor: kSurfaceTile,
                      side: BorderSide(color: (isCombo ? kAmber : kCyan).withOpacity(0.5)),
                      label: Text(k, style: TextStyle(color: isCombo ? kAmber : kCyan, fontSize: 11.5, fontWeight: FontWeight.w600)),
                      onPressed: () => _sendKey(k),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),

              // Text Input + Send
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textCtrl,
                      onSubmitted: (_) => _sendText(),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: "Type text to send to PC...",
                        hintStyle: const TextStyle(color: kTextDim, fontSize: 13),
                        filled: true,
                        fillColor: kSurfaceTile,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: kCyan.withOpacity(0.35)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: kCyan),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: _sendText,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kCyan,
                        foregroundColor: kBgObsidian,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Icon(Icons.send, size: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}