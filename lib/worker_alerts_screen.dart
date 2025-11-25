import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class WorkerAlertsScreen extends StatefulWidget {
  @override
  State<WorkerAlertsScreen> createState() => _WorkerAlertsScreenState();
}

class _WorkerAlertsScreenState extends State<WorkerAlertsScreen> {
  final db = FirebaseDatabase.instance.ref("workers");

  final FirebaseMessaging messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin notifications =
      FlutterLocalNotificationsPlugin();

  Map<String, dynamic> lastState = {};
  Map<String, int> lastPeriodicNotification = {};

  @override
  void initState() {
    super.initState();
    requestPermission();
    initLocalNotifications();
    setupFCMListener();
  }

  // -------------------- NOTIFICATION SETUP --------------------

  void initLocalNotifications() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: android);
    await notifications.initialize(initSettings);
  }

  void sendNotif(String title, String body) {
    const android = AndroidNotificationDetails(
      'alerts',
      'Worker Alerts',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );
    const details = NotificationDetails(android: android);

    notifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      details,
    );
  }

  bool changed(String workerId, String field, dynamic newValue) {
    final prev = lastState[workerId]?[field];
    if (prev == newValue) return false;

    lastState.putIfAbsent(workerId, () => {});
    lastState[workerId]![field] = newValue;
    return true;
  }

  // ---------------------- ALERT LOGIC ----------------------

  void evaluateAlerts(String workerId, Map data) {
    final fall = data["accidents"]?["fallDetected"] == true;
    final emergency = data["alert"]?["emergency"] == true;

    final temp = (data["vitals"]?["temperatureC"] ?? 0).toDouble();
    final ir = (data["vitals"]?["IR"] ?? 0).toDouble();
    final pressure = (data["environment"]?["pressurehPa"] ?? 0).toDouble();

    // FALL
    if (fall && changed(workerId, "fall", fall)) {
      sendNotif("Fall Detected", "$workerId may have fallen!");
    }

    // SOS
    if (emergency && changed(workerId, "emergency", emergency)) {
      sendNotif("Emergency!", "$workerId pressed the SOS button!");
    }

    // IR sensor misaligned (repeat every 10 sec)
    if (ir < 110000) {
      final now = DateTime.now().millisecondsSinceEpoch;
      const interval = 10000;
      final last = lastPeriodicNotification[workerId] ?? 0;
      if (now - last > interval) {
        sendNotif(
          "Sensor Issue",
          "$workerId’s MAX30102 is not placed correctly.",
        );
        lastPeriodicNotification[workerId] = now;
      }
    }

    // Heart abnormality
    if (ir > 120000 && changed(workerId, "ir_high", true)) {
      sendNotif(
        "Abnormal Heart Activity",
        "$workerId shows abnormal heart activity!",
      );
    }

    // Temperature
    if (temp > 45 && changed(workerId, "temp", temp)) {
      sendNotif(
        "High Temperature",
        "$workerId temperature is above safe limits!",
      );
    }

    // Pressure
    if (pressure > 1500 && changed(workerId, "pressure", pressure)) {
      sendNotif(
        "Abnormal Pressure",
        "$workerId environment pressure too high!",
      );
    }
  }

  // --------------------------- UI ---------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          "Worker Safety Center",
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: StreamBuilder(
        stream: db.onValue,
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data?.snapshot.value == null) {
            return const Center(
              child: Text(
                "No workers yet...",
                style: TextStyle(color: Colors.white70),
              ),
            );
          }

          final workers = Map<String, dynamic>.from(
            snapshot.data!.snapshot.value as Map,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: workers.entries.map((entry) {
              final workerId = entry.key;
              final latest = entry.value["latest"] ?? {};

              evaluateAlerts(workerId, latest);

              final fall = latest["accidents"]?["fallDetected"] ?? false;
              final emergency = latest["alert"]?["emergency"] ?? false;

              final temp = (latest["vitals"]?["temperatureC"] ?? 0).toDouble();
              final ir = (latest["vitals"]?["IR"] ?? 0).toDouble();
              final pressure = (latest["environment"]?["pressurehPa"] ?? 0)
                  .toDouble();

              // --- IR Colors ---
              Color irColor;
              if (ir < 110000) {
                irColor = Colors.orange;
              } else if (ir > 120000) {
                irColor = Colors.redAccent;
              } else {
                irColor = Colors.green;
              }

              // --- Temperature Colors ---
              Color tempColor = temp > 45 ? Colors.redAccent : Colors.green;

              // --- Pressure Colors ---
              Color pressureColor = pressure > 1500
                  ? Colors.redAccent
                  : Colors.green;

              return Container(
                margin: const EdgeInsets.only(bottom: 18),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          workerId.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Icon(
                          Icons.engineering,
                          color: Colors.white70,
                          size: 28,
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    // Status badges row
                    Wrap(
                      spacing: 10,
                      runSpacing: 12,
                      children: [
                        badge("Fall", fall, Icons.warning_amber_rounded),
                        badge("SOS", emergency, Icons.sos_rounded),
                        customBadge("IR", irColor, Icons.monitor_heart),
                        customBadge(
                          "Temp",
                          tempColor,
                          Icons.thermostat_auto_rounded,
                        ),
                        customBadge(
                          "Pressure",
                          pressureColor,
                          Icons.compress_rounded,
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Text(
                      "Temp: ${temp.toStringAsFixed(1)}°C\n"
                      "IR: $ir\n"
                      "Pressure: $pressure hPa",
                      style: const TextStyle(
                        fontSize: 15,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  // Red/green badge
  Widget badge(String label, bool active, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: active ? Colors.redAccent : Colors.green,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Custom color badge (IR, Temp, Pressure)
  Widget customBadge(String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Permissions
  void requestPermission() async {
    await messaging.requestPermission(alert: true, badge: true, sound: true);
  }

  // Foreground push notifications
  void setupFCMListener() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final n = message.notification;
      if (n != null) {
        sendNotif(n.title ?? "Alert", n.body ?? "");
      }
    });
  }
}
