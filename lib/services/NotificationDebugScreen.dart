// debug_notification_screen.dart
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:onewinner/color/colors.dart';

class DebugNotificationScreen extends StatefulWidget {
  const DebugNotificationScreen({super.key});

  @override
  State<DebugNotificationScreen> createState() =>
      _DebugNotificationScreenState();
}

class _DebugNotificationScreenState extends State<DebugNotificationScreen> {
  String? _deviceId;
  bool? _permissionGranted;

  @override
  void initState() {
    super.initState();
    _loadNotificationStatus();
  }

  Future<void> _loadNotificationStatus() async {
    try {
      // ✅ CORRECT: permission returns bool, not int
      final deviceId = OneSignal.User.pushSubscription.id;
      final permissionGranted = OneSignal.Notifications.permission;

      setState(() {
        _deviceId = deviceId;
        _permissionGranted = permissionGranted;
      });

      print("📱 Device ID: $deviceId");
      print("📱 Permission Granted: $permissionGranted");
    } catch (e) {
      print("❌ Error loading notification status: $e");
    }
  }

  Future<void> _requestPermission() async {
    await OneSignal.Notifications.requestPermission(true);
    await Future.delayed(const Duration(milliseconds: 500));
    await _loadNotificationStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primary,
      appBar: AppBar(
        title: const Text('Notification Debug'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildInfoCard(),
            const SizedBox(height: 20),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    final hasDeviceId = _deviceId != null && _deviceId!.isNotEmpty;

    return Card(
      color: const Color(0xFF1A2F2A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Notification Status",
              style: TextStyle(
                color: Colors.amber,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildInfoRow("Device ID", _deviceId ?? 'Not available'),
            const Divider(color: Colors.white24),
            _buildInfoRow(
              "Permission Granted",
              _permissionGranted == true
                  ? "✅ Yes"
                  : _permissionGranted == false
                  ? "❌ No"
                  : "⚠️ Unknown",
            ),
            const Divider(color: Colors.white24),
            _buildInfoRow("Device Registered", hasDeviceId ? "✅ Yes" : "❌ No"),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Text(
            value,
            style: TextStyle(
              color: value.contains('✅') ? Colors.green : Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _requestPermission,
            icon: const Icon(Icons.notifications_active),
            label: const Text("Request Permission"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _loadNotificationStatus,
            icon: const Icon(Icons.refresh),
            label: const Text("Refresh Status"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
