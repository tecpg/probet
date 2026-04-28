// lib/services/notification_service.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:get/get.dart';
import 'package:onewinner/api/apiConfig.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  NotificationService._internal();

  static const String ONESIGNAL_APP_ID = "080dec30-431d-4862-9dee-9d29d6c28759";

  String? _userId;

  // ========================= INIT =========================
  Future<void> initialize() async {
    try {
      print("🚀 Initializing OneSignal...");

      OneSignal.initialize(ONESIGNAL_APP_ID);
      OneSignal.Debug.setLogLevel(OSLogLevel.verbose);

      // 🔥 Request permission
      final granted = await OneSignal.Notifications.requestPermission(true);

      print("📱 Notification permission: $granted");

      if (!granted) {
        print("⚠️ Permission not granted — notifications won't work");
        return;
      }

      // 🔥 Get stable user_id
      final userId = await _getOrCreateUserId();
      _userId = userId;

      // 🔥 Link user to OneSignal
      await OneSignal.login(userId);
      print("🔗 Linked to OneSignal user: $userId");

      // wait for subscription to stabilize
      await Future.delayed(const Duration(seconds: 2));

      final subId = OneSignal.User.pushSubscription.id;
      print("📱 OneSignal subscription ID: $subId");

      // 🔥 Register user with backend
      await _registerUser(userId);

      // 🔔 Notification click handler
      OneSignal.Notifications.addClickListener((event) {
        final data = event.notification.additionalData;
        print("🔔 Notification clicked: $data");

        if (data != null && data['fixture_id'] != null) {
          Get.toNamed('/fixture-details', arguments: data['fixture_id']);
        }
      });

      print("✅ OneSignal initialized successfully");
    } catch (e) {
      print("❌ OneSignal init error: $e");
    }
  }

  // ========================= USER ID =========================
  Future<String> _getOrCreateUserId() async {
    final prefs = await SharedPreferences.getInstance();

    String? userId = prefs.getString('user_id');

    if (userId == null) {
      userId = const Uuid().v4();
      await prefs.setString('user_id', userId);
      print("🆕 Generated user_id: $userId");
    } else {
      print("♻️ Existing user_id: $userId");
    }

    return userId;
  }

  // ========================= REGISTER USER =========================
  Future<void> _registerUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getString('user_registered');
    if (saved == userId) {
      print("✅ User already registered");
      return;
    }

    final deviceInfo = await _getDeviceInfo();
    final packageInfo = await PackageInfo.fromPlatform();

    print("📤 Registering user with backend...");
    print("User ID: $userId");

    try {
      final response = await http.post(
        Uri.parse("${ApiConfig.baseUrl}/device/register"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": userId,
          "device_model": deviceInfo['device_model'],
          "app_version": packageInfo.version,
        }),
      );

      if (response.statusCode == 200) {
        await prefs.setString('user_registered', userId);
        print("✅ User registered successfully");
      } else {
        print("❌ Registration failed: ${response.statusCode}");
        print("Response: ${response.body}");
      }
    } catch (e) {
      print("❌ Network error during registration: $e");
    }
  }

  // ========================= DEVICE INFO =========================
  Future<Map<String, String>> _getDeviceInfo() async {
    final deviceInfo = DeviceInfoPlugin();

    try {
      final context = Get.context;

      if (context != null &&
          Theme.of(context).platform == TargetPlatform.android) {
        final android = await deviceInfo.androidInfo;
        return {"device_model": android.model};
      } else {
        final ios = await deviceInfo.iosInfo;
        return {"device_model": ios.model};
      }
    } catch (e) {
      print("Error getting device info: $e");
      return {"device_model": "Unknown"};
    }
  }

  // ========================= PUBLIC =========================
  String? get userId => _userId;

  Future<bool> isUserRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('user_registered') != null;
  }
}
