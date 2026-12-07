// Flutter iPhone 12 mini 3D RGB Cyber-HUD Widget & Remote Input App (lib/main.dart)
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

const Color kBgObsidian = Color(0xFF050911);
const Color kSurfaceDark = Color(0xFF0A1220);
const Color kCyan = Color(0xFF00F0FF);
const Color kAmber = Color(0xFFFF9E00);
const Color kTextDim = Color(0xFF7D93B2);

const String kDefaultHost = "192.168.18.102:8090";

// RGB neon palette matching the 3D Stream-Deck keycap look
const List<Color> kRgbNeonRing = [
  Color(0xFF00F0FF), // Cyan
  Color(0xFF00FF9C), // Emerald
  Color(0xFFC084FC), // Violet
  Color(0xFFFF6B4A), // Coral
  Color(0xFF38BDF8), // Sky Blue
  Color(0xFFA3E635), // Lime
  Color(0xFFEC4899), // Magenta
  Color(0xFFFF9E00), // Amber
];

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
  final bool isAmber;
  final String type;

  ShortcutItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.isAmber,
    required this.type,
  });

  factory ShortcutItem.fromJson(Map<String, dynamic> j) {
    final isAmber = (j["color"] ?? "cyan").toString().toLowerCase() == "amber";
    return ShortcutItem(
      id: j["id"].toString(),
      label: (j["label"] ?? j["id"]).toString(),
      icon: mapIcon((j["icon"] ?? "apps").toString()),
      isAmber: isAmber,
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
          surface: kSurfaceDark,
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

class _HudDashboardScreenState extends State<HudDashboardScreen> with SingleTickerProviderStateMixin {
  String _host = kDefaultHost;
  String _hostName = "DESKTOP-LDR1L4S";
  bool _online = false;
  bool _loading = true;
  List<ShortcutItem> _shortcuts = [];
  late AnimationController _rgbController;

  @override
  void initState() {
    super.initState();
    _rgbController = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
    _fetchShortcuts();
  }

  @override
  void dispose() {
    _rgbController.dispose();
    super.dispose();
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
            _hostName = (data["host"] ?? _hostName).toString();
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
          backgroundColor: ok ? kSurfaceDark : const Color(0xFF3B0D14),
          content: Text(msg, style: TextStyle(color: ok ? kCyan : const Color(0xFFFF6B6B), fontSize: 12)),
          duration: const Duration(milliseconds: 1000),
        ),
      );
  }

  Future<void> _editHostDialog() async {
    final ctrl = TextEditingController(text: _host);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurfaceDark,
        title: const Text("PC HOST ADDRESS", style: TextStyle(color: kCyan, fontSize: 15, letterSpacing: 1)),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "192.168.18.102:8090",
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.35),
            radius: 1.2,
            colors: [Color(0xFF0C1A2E), kBgObsidian],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Cyber-HUD Header
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF122238), Color(0xFF08101C)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: (_online ? kCyan : kAmber).withOpacity(0.55), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: (_online ? kCyan : kAmber).withOpacity(0.18),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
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
                            color: (_online ? const Color(0xFF00FF9C) : const Color(0xFFFF4D4D)).withOpacity(0.8),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: GestureDetector(
                        onTap: _editHostDialog,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "$_hostName // ${_online ? 'CONNECTED' : 'OFFLINE'}",
                              style: TextStyle(
                                color: _online ? const Color(0xFF00FF9C) : kAmber,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            Text(_host, style: const TextStyle(color: kTextDim, fontSize: 10.5)),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _editHostDialog,
                      icon: const Icon(Icons.settings_ethernet, color: kTextDim, size: 18),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _fetchShortcuts,
                      icon: const Icon(Icons.refresh, color: kCyan, size: 20),
                    ),
                  ],
                ),
              ),

              // 3D RGB Keycap Shortcut Grid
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
                                Text(_online ? "No shortcuts found" : "Cannot reach $_host", style: const TextStyle(color: kTextDim, fontSize: 13)),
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
                        : AnimatedBuilder(
                            animation: _rgbController,
                            builder: (context, _) {
                              return GridView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 0.98,
                                ),
                                itemCount: _shortcuts.length,
                                itemBuilder: (context, index) {
                                  final item = _shortcuts[index];
                                  final c1 = kRgbNeonRing[(index + (_rgbController.value * kRgbNeonRing.length).floor()) % kRgbNeonRing.length];
                                  final c2 = kRgbNeonRing[(index + 1 + (_rgbController.value * kRgbNeonRing.length).floor()) % kRgbNeonRing.length];
                                  final glowColor = item.isAmber ? kAmber : c1;
                                  return Keycap3DTile(
                                    item: item,
                                    borderColors: item.isAmber ? [kAmber, const Color(0xFFFF4D4D)] : [c1, c2],
                                    glowColor: glowColor,
                                    onTap: () => _runShortcut(item),
                                  );
                                },
                              );
                            },
                          ),
              ),

              // 3D Glowing KEYBOARD & MOUSE Button
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => RemoteInputScreen(baseUrl: _baseUrl)),
                    );
                  },
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF00F0FF), Color(0xFF0099B8)],
                      ),
                      boxShadow: [
                        BoxShadow(color: kCyan.withOpacity(0.45), blurRadius: 16, offset: const Offset(0, 3)),
                      ],
                      border: Border.all(color: Colors.white.withOpacity(0.55), width: 1),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.keyboard_alt_outlined, color: kBgObsidian, size: 20),
                        SizedBox(width: 8),
                        Text(
                          "KEYBOARD & MOUSE",
                          style: TextStyle(color: kBgObsidian, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Keycap3DTile extends StatefulWidget {
  final ShortcutItem item;
  final List<Color> borderColors;
  final Color glowColor;
  final VoidCallback onTap;

  const Keycap3DTile({
    super.key,
    required this.item,
    required this.borderColors,
    required this.glowColor,
    required this.onTap,
  });

  @override
  State<Keycap3DTile> createState() => _Keycap3DTileState();
}

class _Keycap3DTileState extends State<Keycap3DTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 80),
        child: Container(
          padding: const EdgeInsets.all(2.2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: widget.borderColors,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.glowColor.withOpacity(_pressed ? 0.65 : 0.30),
                blurRadius: _pressed ? 16 : 10,
                offset: const Offset(0, 4),
              ),
              const BoxShadow(
                color: Colors.black,
                blurRadius: 6,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF172740), Color(0xFF09111F), Color(0xFF050A14)],
              ),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.24), width: 1.2),
                bottom: BorderSide(color: Colors.black.withOpacity(0.9), width: 3.0),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.glowColor.withOpacity(0.10),
                    boxShadow: [
                      BoxShadow(color: widget.glowColor.withOpacity(0.25), blurRadius: 10),
                    ],
                  ),
                  child: Icon(widget.item.icon, color: widget.item.isAmber ? kAmber : const Color(0xFF8FF7FF), size: 25),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.item.label.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFEAF6FF),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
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
  bool _symbolsMode = false;
  bool _shift = false;
  double _accumDx = 0;
  double _accumDy = 0;
  DateTime _lastSend = DateTime.fromMillisecondsSinceEpoch(0);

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
    // Non-linear acceleration so slow drags are precise and fast flicks cross the full screen
    final speed = d.delta.distance;
    final gain = 2.4 + (speed * 0.22).clamp(0.0, 4.5);
    _accumDx += d.delta.dx * gain;
    _accumDy += d.delta.dy * gain;

    final now = DateTime.now();
    if (now.difference(_lastSend).inMilliseconds >= 25) {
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

  void _sendText(String txt) {
    HapticFeedback.lightImpact();
    _postJson("/input/key", {"text": txt});
  }

  void _sendKey(String key) {
    HapticFeedback.lightImpact();
    _postJson("/input/key", {"key": key});
  }

  void _click(String btn) {
    HapticFeedback.mediumImpact();
    _postJson("/input/click", {"button": btn});
  }

  Widget _buildKeyCap(String label, {int flex = 1, Color accent = kCyan, VoidCallback? onTap}) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap ?? () => _sendText(_shift ? label.toUpperCase() : label),
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF192B45), Color(0xFF0A1424)],
                ),
                border: Border.all(color: accent.withOpacity(0.45), width: 1),
                boxShadow: [
                  BoxShadow(color: accent.withOpacity(0.15), blurRadius: 5, offset: const Offset(0, 2)),
                ],
              ),
              child: Text(
                (_shift && label.length == 1) ? label.toUpperCase() : label,
                style: TextStyle(color: accent == kAmber ? kAmber : const Color(0xFFD8F6FF), fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row1 = _symbolsMode ? ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"] : ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"];
    final row2 = _symbolsMode ? ["-", "/", ":", ";", "(", ")", "\$", "&", "@", "\""] : ["a", "s", "d", "f", "g", "h", "j", "k", "l"];
    final row3 = _symbolsMode ? [".", ",", "?", "!", "'", "_", "+", "="] : ["z", "x", "c", "v", "b", "n", "m"];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.3),
            radius: 1.2,
            colors: [Color(0xFF0C1A2E), kBgObsidian],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            child: Column(
              children: [
                // Header
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new, color: kCyan, size: 18),
                    ),
                    const Expanded(
                      child: Text(
                        "REMOTE INPUT",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1.4),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _sendKey("Alt+Tab"),
                      icon: const Icon(Icons.tab, color: kAmber, size: 19),
                      tooltip: "Alt+Tab",
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Quick Command Row
                Row(
                  children: [
                    _buildKeyCap("Esc", accent: kAmber, onTap: () => _sendKey("Esc")),
                    _buildKeyCap("Tab", accent: kCyan, onTap: () => _sendKey("Tab")),
                    _buildKeyCap("Ctrl+C", accent: kAmber, onTap: () => _sendKey("Ctrl+C")),
                    _buildKeyCap("Ctrl+V", accent: kAmber, onTap: () => _sendKey("Ctrl+V")),
                    _buildKeyCap("Win", accent: kCyan, onTap: () => _sendKey("Win")),
                  ],
                ),
                const SizedBox(height: 6),

                // On-Screen 3D Cyber Keyboard
                Row(children: row1.map((k) => _buildKeyCap(k)).toList()),
                Row(children: row2.map((k) => _buildKeyCap(k)).toList()),
                Row(
                  children: [
                    _buildKeyCap(_shift ? "SHIFT" : "⇧", flex: 2, accent: _shift ? kAmber : kCyan, onTap: () => setState(() => _shift = !_shift)),
                    ...row3.map((k) => _buildKeyCap(k)),
                    _buildKeyCap("⌫", flex: 2, accent: kAmber, onTap: () => _sendKey("Backspace")),
                  ],
                ),
                Row(
                  children: [
                    _buildKeyCap(_symbolsMode ? "ABC" : "123", flex: 2, accent: kAmber, onTap: () => setState(() => _symbolsMode = !_symbolsMode)),
                    _buildKeyCap("space", flex: 5, onTap: () => _sendKey("Space")),
                    _buildKeyCap(".", flex: 1, onTap: () => _sendText(".")),
                    _buildKeyCap("↵", flex: 2, accent: kCyan, onTap: () => _sendKey("Enter")),
                  ],
                ),
                const SizedBox(height: 10),

                // Full-Screen Accelerated Trackpad
                Expanded(
                  child: GestureDetector(
                    onPanUpdate: _onPanUpdate,
                    onTap: () => _click("left"),
                    onDoubleTap: () => _click("double"),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF0E1D33), Color(0xFF070F1B)],
                        ),
                        border: Border.all(color: kCyan.withOpacity(0.55), width: 1.3),
                        boxShadow: [
                          BoxShadow(color: kCyan.withOpacity(0.18), blurRadius: 14),
                        ],
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.ads_click, color: kCyan, size: 30),
                          SizedBox(height: 6),
                          Text("TOUCH TRACKPAD", style: TextStyle(color: kCyan, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                          SizedBox(height: 3),
                          Text("Drag to move across full screen • Tap to click", style: TextStyle(color: kTextDim, fontSize: 10.5)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // 3D Left & Right Click Buttons
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () => _click("left"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D1B2E),
                            foregroundColor: kCyan,
                            side: BorderSide(color: kCyan.withOpacity(0.7)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("Left Click", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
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
                            backgroundColor: const Color(0xFF0D1B2E),
                            foregroundColor: kAmber,
                            side: BorderSide(color: kAmber.withOpacity(0.7)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("Right Click", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}