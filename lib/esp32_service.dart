import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Typed representation of the /status JSON response from the ESP32.
/// `null` is used throughout to mean "ESP32 unreachable".
class Esp32Status {
  final bool connected;
  final String state;

  Esp32Status({required this.connected, required this.state});

  factory Esp32Status.fromJson(Map<String, dynamic> json) {
    return Esp32Status(
      connected: json['connected'] == true,
      state: (json['state'] as String?) ?? 'idle',
    );
  }
}

/// Talks to the ESP32 over plain HTTP on your local WiFi network.
/// Set [esp32Ip] to whatever static/local IP you give the ESP32 in your
/// sketch.
///
/// Architecture: the Flutter app streams scanned color data to the ESP8266
/// on every capture frame via /color. The ESP8266 makes its own movement
/// decisions based on that data — no rotation commands are sent from the
/// app. The app just watches the camera feed.
class Esp32Service {
  Esp32Service._();
  static final Esp32Service instance = Esp32Service._();

  /// TODO: change to your ESP32's real LAN IP (static IP set in the sketch).
  String esp32Ip = '192.168.1.50';

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.http(esp32Ip, path, query);

  /// Stream the detected color and context to the ESP8266 so it can
  /// decide how to move. Called on every camera frame.
  Future<bool> sendColorData({
    required int r,
    required int g,
    required int b,
    required String medicineName,
    required int roomNumber,
    required double matchScore,
  }) =>
      _get('/color', {
        'r': r.toString(),
        'g': g.toString(),
        'b': b.toString(),
        'name': medicineName,
        'room': roomNumber.toString(),
        'score': matchScore.toStringAsFixed(3),
      });

  /// Color matched on camera -> ESP8266 drives toward the target.
  /// [roomNumber] is required so the ESP8266 can look up the pre-programmed
  /// turn angle for the correct room.
  Future<bool> notifyFound(
          String medicineId, String medicineName, int roomNumber) =>
      _get('/found', {
        'id': medicineId,
        'name': medicineName,
        'room': roomNumber.toString(),
      });

  /// Cancel/abort the whole scan (e.g. user backs out of camera screen).
  Future<bool> stopScan() => _get('/stop');

  Future<bool> _get(String path, [Map<String, String>? query]) async {
    try {
      final res = await http
          .get(_uri(path, query))
          .timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (e) {
      // ignore: avoid_print
      print('ESP32 request failed ($path): $e');
      return false;
    }
  }

  /// Returns parsed status, or null if the ESP32 didn't respond
  /// (unreachable / wrong IP / not on WiFi). Used to drive the
  /// "ESP32 disconnected" banner and to surface the robot's
  /// current state (idle / searching / turning / driving / arrived).
  Future<Esp32Status?> getStatus() async {
    try {
      final res =
          await http.get(_uri('/status')).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        return Esp32Status.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}
    return null;
  }

  /// Polls /status on an interval and reports the current status.
  /// `status` is null when the ESP32 is unreachable.
  /// Call `sub.cancel()` when the widget using it is disposed.
  StreamSubscription<Esp32Status?> watchStatus(
    void Function(Esp32Status? status) onChange, {
    Duration interval = const Duration(seconds: 4),
  }) {
    final controller = StreamController<Esp32Status?>();
    Timer.periodic(interval, (_) async {
      controller.add(await getStatus());
    });
    // Fire one immediately instead of waiting for the first tick.
    getStatus().then((s) => controller.add(s));
    return controller.stream.listen(onChange);
  }
}