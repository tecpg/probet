import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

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

  static Future<List<dynamic>> fetchMarketTips(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.kingsbettingtips.com/kbtapp-ios/get_free_tips.php";

    Uri uri = Uri.parse(baseUrl);

    // Create a map to hold your string value
    Map<String, String> data = {'pickType': pickType};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        var tip = jsonDecode(response.body);

        // Check if the response contains an error
        if (tip is Map && tip.containsKey('error') && tip['error'] == true) {
          // Show a dialog with the error message
          _showErrorDialog(
            context,
            tip['message'] ?? 'Unknown error occurred.',
          );
          return []; // Return empty list in case of error
        } else {
          print(tip);
          // Handle successful response
          return tip;
        }
      } else {
        // Handle non-200 status code
        _showErrorDialog(
          context,
          'Failed to fetch tips. Please try again later.',
        );
        return [];
      }
    } catch (e) {
      // Handle unexpected errors
      _showErrorDialog(context, 'An error occurred');
      return [];
    }
  }

  static Future<List<dynamic>> fetchMarketTipsResult(
    BuildContext context,
    String pickType,
    String mDate,
  ) async {
    const String baseUrl =
        "https://www.kingsbettingtips.com/kbtapp-ios/get_onewinner_free_tip_results.php";

    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'date': mDate, 'pickType': pickType};

    print(mDate);

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        var tipResults = jsonDecode(response.body);
        print(tipResults);

        if (tipResults is Map && tipResults['error'] == true) {
          _showErrorDialog(
            context,
            tipResults['message'] ?? 'Unknown error occurred.',
          );
          return [];
        } else {
          // ✅ Only return the predictions array
          return tipResults['predictions'] ?? [];
        }
      } else {
        _showErrorDialog(
          context,
          'Failed to fetch tips. Please try again later.',
        );
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, 'An error occurred: $e');
      return [];
    }
  }

  static Future<List<dynamic>> fetchPrimaTips(BuildContext context) async {
    const String baseUrl =
        "https://delay-btn-bot-7aad7bcd56bd.herokuapp.com/fixtures/today";

    Uri uri = Uri.parse(baseUrl);

    try {
      // Use GET instead of POST
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        var tip = jsonDecode(response.body);

        // If FastAPI returns an error object
        if (tip is Map && tip.containsKey('error')) {
          _showErrorDialog(context, tip['error'] ?? 'Unknown error occurred.');
          return [];
        } else if (tip is List) {
          // Successful response
          return tip;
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
      _showErrorDialog(context, 'An error occurred: $e');
      return [];
    }
  }

  static Future<List<dynamic>> fetchPrimaTipsResults(
    BuildContext context,
    String mDate,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/onewinner/get_prima_results.php";

    Uri uri = Uri.parse(baseUrl);

    // Create a map to hold your string value
    Map<String, String> data = {'date': mDate, 'pickType': pickType};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        var tip = jsonDecode(response.body);

        // Check if the response contains an error
        if (tip is Map && tip.containsKey('error') && tip['error'] == true) {
          // Show a dialog with the error message
          _showErrorDialog(
            context,
            tip['message'] ?? 'Unknown error occurred.',
          );
          return []; // Return empty list in case of error
        } else {
          print(tip);
          // Handle successful response
          return tip;
        }
      } else {
        // Handle non-200 status code
        _showErrorDialog(
          context,
          'Failed to fetch tips. Please try again later.',
        );
        return [];
      }
    } catch (e) {
      // Handle unexpected errors
      _showErrorDialog(context, 'An error occurred');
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
