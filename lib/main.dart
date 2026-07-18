<<<<<<< HEAD
import 'dart:async';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'firebase_options.dart';
import 'esp32_service.dart';
import 'camera_scan_screen.dart';
=======
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/medicine_list_screen.dart';
import 'screens/history_screen.dart';
import 'theme/glass_theme.dart';
import 'dart:ui';
import 'screens/entry_screen.dart';
>>>>>>> a390b354b531718777c7c761207adcaa7c615675

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
<<<<<<< HEAD
  await Permission.camera.request();
  runApp(const RobotDisplayApp());
}

class RobotDisplayApp extends StatelessWidget {
  const RobotDisplayApp({super.key});
=======
  runApp(const HospitalDeliveryApp());
}

class HospitalDeliveryApp extends StatelessWidget {
  const HospitalDeliveryApp({super.key});
>>>>>>> a390b354b531718777c7c761207adcaa7c615675

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
<<<<<<< HEAD
      title: 'Robot Display',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFEFF5FF),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2F80ED),
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
      ),
      home: const RobotHomeScreen(),
=======
      title: 'Hospital Delivery System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.transparent,
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const EntryScreen(nextScreen: HomeScreen()),
>>>>>>> a390b354b531718777c7c761207adcaa7c615675
    );
  }
}

<<<<<<< HEAD
/// Fixed medicine-name -> color mapping.
/// Add more medicines here as needed — just lowercase the key.
final Map<String, Color> medicineColorMap = {
  'paracetamol': Colors.purple,
  'dolo650': Colors.orange,
  'crocin': Colors.red,
  'combiflam': Colors.green,
  'azithromycin': Colors.blue,
  'ibuprofen': Colors.yellow,
  'amoxicillin': Colors.pink,
  'metformin': Colors.teal,
  'parachute': Colors.brown,
};

/// Human-readable labels for the known medicines above.
final Map<String, String> medicineColorLabelMap = {
  'paracetamol': 'Purple',
  'dolo650': 'Orange',
  'crocin': 'Red',
  'combiflam': 'Green',
  'azithromycin': 'Blue',
  'ibuprofen': 'Yellow',
  'amoxicillin': 'Pink',
  'metformin': 'Teal',
  'parachute': 'Brown',
};

/// Returns the mapped color for a medicine name, or a random
/// (but consistent) fallback color if the name isn't in the map.
Color colorForMedicine(String name) {
  final key = name.trim().toLowerCase();
  if (medicineColorMap.containsKey(key)) {
    return medicineColorMap[key]!;
  }
  final hash = key.hashCode;
  return Color.fromARGB(
    255,
    100 + (hash & 0x7F),
    100 + ((hash >> 8) & 0x7F),
    100 + ((hash >> 16) & 0x7F),
  );
}

/// Returns a readable label for a color: the known name if it's in the
/// fixed map, otherwise a generic "Custom" label.
String colorLabelForMedicine(String name) {
  final key = name.trim().toLowerCase();
  return medicineColorLabelMap[key] ?? 'Custom';
}

class MedicineDose {
  final String id;
  final String name;
  final int roomNumber;
  final DateTime scheduledTime;
  final Color targetColor;
  final bool given;

  MedicineDose({
    required this.id,
    required this.name,
    required this.roomNumber,
    required this.scheduledTime,
    required this.targetColor,
    required this.given,
  });

  factory MedicineDose.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    final ts = d['scheduledTime'];
    final scheduled = ts is Timestamp ? ts.toDate() : DateTime.now();
    final name = d['medicineName'] ?? 'Unknown';

    return MedicineDose(
      id: doc.id,
      name: name,
      roomNumber: (d['roomNumber'] ?? 0) as int,
      scheduledTime: scheduled,
      targetColor: colorForMedicine(name),
      given: (d['status'] ?? 'pending') != 'pending',
    );
  }

  /// 12-hour clock with AM/PM, e.g. "2:05 PM".
  String get timingLabel {
    int hour12 = scheduledTime.hour % 12;
    if (hour12 == 0) hour12 = 12;
    final m = scheduledTime.minute.toString().padLeft(2, '0');
    final period = scheduledTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$m $period';
  }

  String get colorLabel => colorLabelForMedicine(name);

  bool get isDueNow => !given && DateTime.now().isAfter(scheduledTime);

  /// "2h 15m left", "5m left", or "Due now" — time remaining until the
  /// camera is scheduled to open for this dose.
  String get countdownLabel {
    if (given) return 'Delivered';
    final diff = scheduledTime.difference(DateTime.now());
    if (diff.isNegative) return 'Due now';
    final hours = diff.inHours;
    final minutes = diff.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m left';
    if (minutes > 0) return '${minutes}m left';
    return 'Starting now';
  }

  /// True once we're within [window] of the scheduled time and it hasn't
  /// passed yet by more than that same window (so we don't also fire for
  /// doses that are simply overdue by hours).
  bool isUpcomingWithin(Duration window) {
    if (given) return false;
    final now = DateTime.now();
    final diff = scheduledTime.difference(now);
    return diff <= window && diff > -window;
  }
}

class RobotHomeScreen extends StatefulWidget {
  const RobotHomeScreen({super.key});

  @override
  State<RobotHomeScreen> createState() => _RobotHomeScreenState();
}

class _RobotHomeScreenState extends State<RobotHomeScreen> {
  final _ipController =
      TextEditingController(text: Esp32Service.instance.esp32Ip);
  bool _esp32Connected = true;
  String? _esp32State;
  StreamSubscription<Esp32Status?>? _connectionSub;

  // --- Auto-scan tracking ---
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _doseSub;
  List<MedicineDose> _doses = [];
  bool _loading = true;
  Object? _streamError;
  Timer? _autoCheckTimer;
  final Set<String> _autoTriggeredIds = {};
  bool _cameraScreenOpen = false;

  static const _autoOpenWindow = Duration(minutes: 1);

  @override
  void initState() {
    super.initState();
    _connectionSub = Esp32Service.instance.watchStatus((status) {
      if (mounted) {
        setState(() {
          _esp32Connected = status != null;
          _esp32State = status?.state;
        });
      }
    });

    _doseSub = FirebaseFirestore.instance
        .collection('deliveries')
        .where('status', isEqualTo: 'pending')
        .orderBy('scheduledTime')
        .snapshots()
        .listen(
      (snapshot) {
        if (!mounted) return;
        setState(() {
          _doses = snapshot.docs.map((d) => MedicineDose.fromDoc(d)).toList();
          _loading = false;
          _streamError = null;
        });
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _streamError = e;
          _loading = false;
        });
      },
    );

    // Check every 5 seconds whether any dose has entered the 1-minute
    // auto-open window.
    _autoCheckTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _checkForAutoScan();
      if (mounted) setState(() {}); // refresh countdown labels on cards
    });
  }

  void _checkForAutoScan() {
    if (_cameraScreenOpen) return; // already scanning something
    for (final dose in _doses) {
      if (_autoTriggeredIds.contains(dose.id)) continue;
      if (dose.isUpcomingWithin(_autoOpenWindow)) {
        _autoTriggeredIds.add(dose.id);
        _startScan(dose, auto: true);
        break; // only auto-open one at a time
      }
    }
  }

  @override
  void dispose() {
    _connectionSub?.cancel();
    _doseSub?.cancel();
    _autoCheckTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          _buildBackgroundGlow(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_esp32Connected) _buildEmergencyBanner(),
                  _buildHeader(),
                  const SizedBox(height: 16),
                  _buildEsp32IpCard(),
                  const SizedBox(height: 16),
                  const Text(
                    'Tap to scan for it · camera auto-opens 1 min before dose time',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: _buildMedicineList()),
=======
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    MedicineListScreen(),
    HistoryScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return RoyalBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: _screens[_currentIndex],
        bottomNavigationBar: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.10),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.2)),
                ),
              ),
              child: BottomNavigationBar(
                currentIndex: _currentIndex,
                onTap: (index) => setState(() => _currentIndex = index),
                backgroundColor: Colors.transparent,
                elevation: 0,
                selectedItemColor: GlassColors.accentGold,
                unselectedItemColor: Colors.white70,
                items: const [
                  BottomNavigationBarItem(icon: Icon(Icons.medication), label: 'Medicines'),
                  BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
>>>>>>> a390b354b531718777c7c761207adcaa7c615675
                ],
              ),
            ),
          ),
<<<<<<< HEAD
        ],
      ),
    );
  }

  Widget _buildEmergencyBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.red.shade700,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
          SizedBox(width: 8),
          Text(
            'ESP32 NOT CONNECTED',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundGlow() {
    return Stack(
      children: [
        Positioned(
          top: -60,
          right: -40,
          child: _glowCircle(220, const Color(0xFF2F80ED).withOpacity(0.25)),
        ),
        Positioned(
          bottom: -80,
          left: -60,
          child: _glowCircle(260, const Color(0xFF56CCF2).withOpacity(0.2)),
        ),
      ],
    );
  }

  Widget _glowCircle(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );

  Widget _buildHeader() {
    return Row(
      children: [
        const Icon(Icons.smart_toy, color: Color(0xFF2F80ED), size: 30),
        const SizedBox(width: 10),
        const Text(
          'Robot Status',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF14213D),
          ),
        ),
      ],
    );
  }

  Widget _buildEsp32IpCard() {
    final stateLabel = _esp32State != null ? _stateLabel(_esp32State!) : null;
    return _GlassCard(
      child: Row(
        children: [
          const Icon(Icons.wifi, color: Color(0xFF2F80ED)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _ipController,
                  decoration: const InputDecoration(
                    labelText: 'ESP32 IP address',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onChanged: (v) => Esp32Service.instance.esp32Ip = v.trim(),
                ),
                if (stateLabel != null) ...[
                  const SizedBox(height: 2),
                  stateLabel,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stateLabel(String state) {
    final (icon, color) = switch (state) {
      'idle' => (Icons.wifi, const Color(0xFF2F80ED)),
      'searching' => (Icons.radar, Colors.orange),
      'turning' => (Icons.turn_right, Colors.orange),
      'driving' => (Icons.directions_car, Colors.green),
      'arrived' => (Icons.location_on, Colors.green),
      _ => (Icons.info_outline, Colors.grey),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          state,
          style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildMedicineList() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2F80ED)),
      );
    }
    if (_streamError != null) {
      return _GlassCard(
        borderColor: Colors.red,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Firestore error:\n$_streamError',
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ),
      );
    }
    if (_doses.isEmpty) {
      return _GlassCard(
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'No pending doses. Waiting for schedule from doctor app...',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: _doses.length,
      itemBuilder: (context, i) => _buildDoseCard(_doses[i]),
    );
  }

  Widget _buildDoseCard(MedicineDose dose) {
    final soon = dose.isUpcomingWithin(_autoOpenWindow);
    return Dismissible(
      key: ValueKey(dose.id),
      direction: DismissDirection.horizontal,
      background: _swipeBackground(Alignment.centerLeft),
      secondaryBackground: _swipeBackground(Alignment.centerRight),
      onDismissed: (_) => _trashDose(dose),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _startScan(dose),
          child: _GlassCard(
            borderColor: dose.isDueNow || soon
                ? const Color(0xFF2F80ED)
                : Colors.white,
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: dose.targetColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black12),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              dose.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          if (soon && !dose.isDueNow)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Starting soon',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.orange,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.access_time,
                              size: 13, color: Colors.black45),
                          const SizedBox(width: 4),
                          Text(
                            dose.timingLabel,
                            style: TextStyle(
                              color: dose.isDueNow
                                  ? const Color(0xFF2F80ED)
                                  : Colors.black54,
                              fontWeight: dose.isDueNow
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '  ·  Room ${dose.roomNumber}'
                            '${dose.isDueNow ? " · Due now" : ""}',
                            style: TextStyle(
                              color: dose.isDueNow
                                  ? const Color(0xFF2F80ED)
                                  : Colors.black54,
                              fontWeight: dose.isDueNow
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            dose.isDueNow
                                ? Icons.notifications_active
                                : Icons.hourglass_bottom,
                            size: 12,
                            color: dose.isDueNow
                                ? Colors.orange
                                : Colors.black45,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            dose.countdownLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: dose.isDueNow
                                  ? Colors.orange
                                  : Colors.black45,
                              fontWeight: dose.isDueNow
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F80ED).withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt,
                      color: Color(0xFF2F80ED), size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _swipeBackground(Alignment alignment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: alignment,
      decoration: BoxDecoration(
        color: Colors.redAccent.withOpacity(0.85),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Icon(Icons.delete, color: Colors.white),
    );
  }

  Future<void> _startScan(MedicineDose dose, {bool auto = false}) async {
    _cameraScreenOpen = true;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScanScreen(
          medicineId: dose.id,
          medicineName: dose.name,
          roomNumber: dose.roomNumber,
          targetColor: dose.targetColor,
        ),
      ),
    );
    _cameraScreenOpen = false;
  }

  Future<void> _trashDose(MedicineDose dose) async {
    await FirebaseFirestore.instance
        .collection('deliveries')
        .doc(dose.id)
        .delete();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Removed ${dose.name}')),
      );
    }
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color borderColor;

  const _GlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.55),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor.withOpacity(0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
=======
>>>>>>> a390b354b531718777c7c761207adcaa7c615675
        ),
      ),
    );
  }
}