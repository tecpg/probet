import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import 'package:onewinner/color/colors.dart';
import 'package:onewinner/main.dart';
import 'package:onewinner/screens/home.dart';
import 'package:onewinner/services/tracking_permission.dart';
import 'package:onewinner/services/tracking_serving.dart';
import 'package:onewinner/subscription_manager.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool showContinue = false;

  @override
  void initState() {
    super.initState();
    _checkNotificationPermission();
    _start();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _start() async {
    // ⏱ wait 2 seconds
    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;

    await _navigateNext();
  }

  Future<void> _navigateNext() async {
    final shouldShow = await TrackingService.shouldShowTrackingScreen();

    if (shouldShow) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const TrackingPrePermissionScreen()),
      );
    } else {
      // ✅ initialize ads even if skipping tracking screen
      await TrackingService.init();

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const Home()),
      );
    }
  }

  Future<void> _checkNotificationPermission() async {
    try {
      // ✅ CORRECT: permission is already a boolean
      final permissionGranted = OneSignal.Notifications.permission;

      print("📱 Notification permission status:");
      print("   - Granted: $permissionGranted");

      if (!permissionGranted) {
        print("⚠️ Notifications not authorized, requesting again...");
        await OneSignal.Notifications.requestPermission(true);

        final newStatus = OneSignal.Notifications.permission;
        print("📱 After request - Granted: $newStatus");
      } else {
        print("✅ Notifications already authorized");
      }

      // Get device ID
      final deviceId = OneSignal.User.pushSubscription.id;
      print("📱 OneSignal Device ID: $deviceId");

      if (deviceId == null || deviceId.isEmpty) {
        print("⚠️ Device ID not available yet, waiting...");
        await Future.delayed(const Duration(seconds: 2));
        final retryId = OneSignal.User.pushSubscription.id;
        print("📱 Retry Device ID: $retryId");
      }
    } catch (e) {
      print("❌ Error checking notification permission: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF122E1D), primary],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/images/pro.png', width: 150, height: 100),
                ],
              ),

              const SizedBox(height: 30),

              // Show loader only when button is NOT visible
              if (!showContinue)
                const CupertinoActivityIndicator(radius: 15, color: secondary),

              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
