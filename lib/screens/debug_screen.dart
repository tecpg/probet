// lib/screens/debug_screen.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';

class DebugNotificationScreen extends StatefulWidget {
  @override
  _DebugNotificationScreenState createState() =>
      _DebugNotificationScreenState();
}

class _DebugNotificationScreenState extends State<DebugNotificationScreen> {
  String _deviceId = "Loading...";
  bool _isRegistered = false;
  String _registrationDate = "Never";

  @override
  void initState() {
    super.initState();
    _loadDeviceInfo();
  }

  Future<void> _loadDeviceInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final deviceId = prefs.getString('device_onesignal_id');
    final registeredAt = prefs.getString('device_registered_at');

    setState(() {
      _deviceId = deviceId ?? "Not registered";
      _isRegistered = deviceId != null;
      _registrationDate = registeredAt != null
          ? DateTime.parse(registeredAt).toLocal().toString()
          : "Never";
    });
  }

  Future<void> _forceReRegister() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('device_onesignal_id');
    await NotificationService().initialize();
    await _loadDeviceInfo();

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Device re-registered!")));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Notification Debug")),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Device Status",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 10),
                    _buildInfoRow(
                      "Registered:",
                      _isRegistered ? "✅ Yes" : "❌ No",
                    ),
                    _buildInfoRow("Device ID:", _deviceId),
                    _buildInfoRow("Registered At:", _registrationDate),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _forceReRegister,
              icon: Icon(Icons.refresh),
              label: Text("Force Re-register"),
              style: ElevatedButton.styleFrom(
                minimumSize: Size(double.infinity, 50),
              ),
            ),
            SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () async {
                final onesignalId = NotificationService().userId;
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text("OneSignal ID"),
                    content: SelectableText(onesignalId ?? "No ID found"),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text("Close"),
                      ),
                      TextButton(
                        onPressed: () {
                          // Copy to clipboard
                          // Add clipboard functionality
                          Navigator.pop(context);
                        },
                        child: Text("Copy"),
                      ),
                    ],
                  ),
                );
              },
              icon: Icon(Icons.copy),
              label: Text("Show OneSignal ID"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
