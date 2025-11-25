import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:worker_safety_app/worker_alerts_screen.dart';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  runApp(WorkerSafetyApp());
}

class WorkerSafetyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Worker Safety Center',
      home: WorkerAlertsScreen(),
    );
  }
}

Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  // This runs when the app is terminated
  print("Background message: ${message.notification?.title}");
}
