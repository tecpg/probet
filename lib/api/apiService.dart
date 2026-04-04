import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:onewinner/api/apiConfig.dart';

class ApiService {
  static void _showErrorDialog(BuildContext context, String message) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  static Future<List<Map<String, dynamic>>> fetchTodayFixtures(
    BuildContext context,
  ) async {
    var box = Hive.box('fixturesBox');
    final String key = 'today';

    // Check cache first
    if (box.containsKey(key)) {
      print('Returning cached data for today');
      List<dynamic> cached = box.get(key);
      // Ensure each item is Map<String, dynamic>
      List<Map<String, dynamic>> fixtures = cached
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .toList();

      // Mark near-live fixtures
      _markNearLive(fixtures);

      return fixtures;
    }

    // Fetch from API
    final String url = "${ApiConfig.baseUrl}/fixtures/today";

    Uri uri = Uri.parse(url);

    try {
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        var decoded = jsonDecode(response.body);

        if (decoded is Map && decoded.containsKey('error')) {
          _showErrorDialog(
            context,
            decoded['error'] ?? 'Unknown error occurred.',
          );
          return [];
        } else if (decoded is List) {
          // Convert each item to Map<String, dynamic> before caching
          List<Map<String, dynamic>> fixtures = decoded
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();

          // Mark near-live fixtures
          _markNearLive(fixtures);

          // Cache locally
          // box.put(key, fixtures);
          print('📦 new data Cache for today');

          return fixtures;
        } else {
          _showErrorDialog(context, 'Unexpected response format.');
          return [];
        }
      } else {
        _showErrorDialog(
          context,
          'Failed to fetch tips. Please try again later.',
        );
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, 'An error occurred');
      print({e});
      return [];
    }
  }

  /// Helper to mark fixtures as near-live
  static void _markNearLive(List<Map<String, dynamic>> fixtures) {
    final now = DateTime.now().toUtc();

    for (var item in fixtures) {
      if (item.containsKey('fixture')) {
        final fixture = item['fixture'];
        final fixtureTime = DateTime.parse(fixture['date']);
        final diffMinutes = fixtureTime.difference(now).inMinutes;

        fixture['isNearLive'] =
            (diffMinutes <= 15 && diffMinutes >= -90) ||
            fixture['status'] == 'LIVE' ||
            fixture['status'] == '1H' ||
            fixture['status'] == '2H';
      }
    }
  }

  static Future<List<Map<String, dynamic>>> fetchFixturesByDate(
    BuildContext context,
    String date,
  ) async {
    var box = Hive.box('fixturesBox');
    final String key = date;

    // ✅ CACHE FIRST
    if (box.containsKey(key)) {
      print('📦 Cache hit for $date');
      List<dynamic> cached = box.get(key);

      return cached
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    final String url = "${ApiConfig.baseUrl}/fixtures/$date";

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        var decoded = jsonDecode(response.body);

        if (decoded is List) {
          List<Map<String, dynamic>> fixtures = decoded
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();

          box.put(key, fixtures); // ✅ cache
          print('📦 new data Cache for $date');
          return fixtures;
        }

        _showErrorDialog(context, 'Unexpected response format.');
        return [];
      }

      _showErrorDialog(context, 'Server error (${response.statusCode})');
      return [];
    } catch (e) {
      _showErrorDialog(context, 'Network error: $e');
      return [];
    }
  }

  static Future<List<dynamic>> fetchPro1x2(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.kingsbettingtips.com/kbtapp-ios/get_pro_1x2_tips.php";

    try {
      final response = await http.post(
        Uri.parse(baseUrl),
        body: {'pickType': pickType},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // If backend returns error as Map
        if (data is Map && data['error'] == true) {
          _showErrorDialog(
            context,
            data['message'] ?? "Unknown error occurred.",
          );
          return [];
        }

        // If backend returns list of tips
        if (data is List) {
          return data;
        }

        // If unexpected response
        _showErrorDialog(context, "Unexpected server response.");
        return [];
      } else {
        _showErrorDialog(context, "Server error. Try again later.");
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, "Network error. Please try again.");
      return [];
    }
  }

  static Future<List<dynamic>> fetchPro1x2Result(
    BuildContext context,

    String mDate,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.kingsbettingtips.com/kbtapp-ios/get_pro_1x2_results.php";

    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'date': mDate, 'pickType': pickType};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // If backend returns error as Map
        if (data is Map && data['error'] == true) {
          _showErrorDialog(
            context,
            data['message'] ?? "Unknown error occurred.",
          );
          return [];
        }

        // If backend returns list of tips
        if (data is List) {
          return data;
        }

        // If unexpected response
        _showErrorDialog(context, "Unexpected server response.");
        return [];
      } else {
        _showErrorDialog(context, "Server error. Try again later.");
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, "Network error. Please try again.");
      return [];
    }
  }

  static Future<List<dynamic>> fetchProCombo(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.kingsbettingtips.com/kbtapp-ios/get_procombo_tips.php";

    try {
      final response = await http.post(
        Uri.parse(baseUrl),
        body: {'pickType': pickType},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // If backend returns error as Map
        if (data is Map && data['error'] == true) {
          _showErrorDialog(
            context,
            data['message'] ?? "Unknown error occurred.",
          );
          return [];
        }

        // If backend returns list of tips
        if (data is List) {
          return data;
        }

        // If unexpected response
        _showErrorDialog(context, "Unexpected server response.");
        return [];
      } else {
        _showErrorDialog(context, "Server error. Try again later.");
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, "Network error. Please try again.");
      return [];
    }
  }

  static Future<List<dynamic>> fetchProComboResult(
    BuildContext context,

    String mDate,
  ) async {
    const String baseUrl =
        "https://www.kingsbettingtips.com/kbtapp-ios/get_procombo_results.php";

    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'date': mDate};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // If backend returns error as Map
        if (data is Map && data['error'] == true) {
          _showErrorDialog(
            context,
            data['message'] ?? "Unknown error occurred.",
          );
          return [];
        }

        // If backend returns list of tips
        if (data is List) {
          return data;
        }

        // If unexpected response
        _showErrorDialog(context, "Unexpected server response.");
        return [];
      } else {
        _showErrorDialog(context, "Server error. Try again later.");
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, "Network error. Please try again.");
      return [];
    }
  }
}
