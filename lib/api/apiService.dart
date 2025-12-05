import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class ApiService {
  static Future<List<dynamic>> fetchBetCodes(BuildContext context) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_booking_codes.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(uri);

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
          // print(tip);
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

  static Future<List<dynamic>> fetchBetCodesByProvider(
    BuildContext context,
    String provider,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_booking_code_by_provider.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'provider': provider, // ✅ Send the provider via POST
        },
      );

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
          // print(tip);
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
      _showErrorDialog(context, 'An error occurred');
      return [];
    }
  }

  static Future<List<dynamic>> fetchBetCodesResult(BuildContext context) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_booking_code_results.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(uri);

      if (response.statusCode == 200) {
        var tip_results = jsonDecode(response.body);

        // Check if the response contains an error
        if (tip_results is Map &&
            tip_results.containsKey('error') &&
            tip_results['error'] == true) {
          // Show a dialog with the error message
          _showErrorDialog(
            context,
            tip_results['message'] ?? 'Unknown error occurred.',
          );
          return []; // Return empty list in case of error
        } else {
          // Handle successful response
          return tip_results;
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
      _showErrorDialog(context, 'Connection error, try again.');
      return [];
    }
  }

  static Future<List<dynamic>> fetchTopbetcodes(BuildContext context) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_top_betcodes.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(uri);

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
          // print(tip);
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

  static Future<List<Map<String, dynamic>>> fetchBetBookies(
    BuildContext context,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_bookies.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(uri);

      if (response.statusCode == 200) {
        var bookie = jsonDecode(response.body);

        // Check if response contains an error
        if (bookie is Map &&
            bookie.containsKey('error') &&
            bookie['error'] == true) {
          _showErrorDialog(
            context,
            bookie['message'] ?? 'Unknown error occurred.',
          );
          return [];
        }

        if (bookie is Map &&
            bookie.containsKey('data') &&
            bookie['data'] is Map &&
            bookie['data'].containsKey('bookies')) {
          final Map<String, dynamic> bookiesMap = bookie['data']['bookies'];

          // Extract values (name and img) before returning
          List<Map<String, dynamic>> extractedBookies = bookiesMap.values.map((
            bookieData,
          ) {
            return {
              'name': bookieData['name'] ?? 'Unknown',
              'bookie': bookieData['bookie'] ?? 'Unknown',
              'img': bookieData['img'] ?? '',
            };
          }).toList();

          return extractedBookies;
        } else {
          return [];
        }
      } else {
        _showErrorDialog(
          context,
          'Failed to fetch bookies. Please try again later.',
        );
        return [];
      }
    } catch (e) {
      _showErrorDialog(context, 'An error occurred');
      return [];
    }
  }

  static Future<Map<String, dynamic>> fetchBetCodePredictions(
    BuildContext context,
    String betcode,
    String bookie,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_betcode_predictions.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(
        uri,
        body: {'betcode': betcode, 'bookie': bookie},
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // Check for error
        if (decoded is Map && decoded['status'] != 200) {
          final message = decoded['message'] ?? 'Unknown error.';
          _showErrorDialog(context, message);
          print('message $message');

          // Check if message contains the error phrase
          final lowerMessage = message.toLowerCase();

          final List<String> errorTriggers = [
            "bet code seems expired/invalid",
            "booking code not found",
            "invalid booking reference",
            "invalid request",
          ];

          if (errorTriggers.any((pattern) => lowerMessage.contains(pattern))) {
            await deleteInvalidBetCode(betcode);
          }

          return {};
        }

        // Ensure structure is valid
        if (decoded['data'] != null) {
          final data = decoded['data'];

          // Extract metadata
          final meta = data['home'] ?? {};

          // Extract predictions
          List<dynamic> lists = data['lists'] ?? [];
          List<Map<String, dynamic>> predictions = lists
              .map<Map<String, dynamic>>((match) {
                final home = match['home'];
                return {
                  'home_team': home['home_team'],
                  'away_team': home['away_team'],
                  'item_name': home['item_name'],
                  'tournament_name': home['tournament_name'],
                  'sport_id': home['sport_id'],
                  'market_name': home['market_name'],
                  'outcome_name': home['outcome_name'],
                  'odd_value': home['odd_value'],
                  'item_date': home['item_date'],
                  'item_utc_date': home['item_utc_date'],
                };
              })
              .toList();

          // Return both meta and predictions
          return {'meta': meta, 'predictions': predictions};
        } else {
          return {};
        }
      } else {
        _showErrorDialog(
          context,
          'Failed to fetch predictions. Please try again later.',
        );
        return {};
      }
    } catch (e) {
      _showErrorDialog(context, 'An unexpected error occurred.');
      return {};
    }
  }

  static Future<Map<String, dynamic>> fetchBetCodeConversion(
    BuildContext context,
    String betcode,
    String from_bookie,
    String to_bookie,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/bookings/get_betcode_conversion.php";

    Uri uri = Uri.parse(baseUrl);

    try {
      final response = await http.post(
        uri,
        body: {
          'betcode': betcode,
          'from_bookie': from_bookie,
          'to_bookie': to_bookie,
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        // print(decoded);

        // Handle server error
        if (decoded is Map &&
            decoded['status'] != 200 &&
            decoded['status'] != null) {
          _showErrorDialog(context, decoded['message'] ?? 'Unknown error.');
          return {};
        }

        final data = decoded['data'];
        if (data == null || data['conversion'] == null) {
          print('⚠️ "conversion" or "data" missing');
          return {};
        }

        final conversion = data['conversion'];
        final dump = conversion['dump'];

        if (dump == null) {
          print('⚠️ "dump" missing in conversion');
          return {};
        }

        final meta = dump['home'] ?? {};
        final destination = dump['destination'] ?? {};
        final startTime = dump['starts_at'];
        final endTime = dump['ends_at'];

        final lists = dump['lists'] ?? [];

        List<Map<String, dynamic>> predictions = lists
            .map<Map<String, dynamic>>((match) {
              return {'destination': match['destination'] ?? {}};
            })
            .toList();

        print(predictions);

        return {
          'conversion': conversion,
          'meta': meta,
          'destination': destination,
          'start_time': startTime,
          'end_time': endTime,
          'predictions': predictions,
        };
      } else {
        _showErrorDialog(
          context,
          'Failed to fetch predictions. Please try again later.',
        );
        return {};
      }
    } catch (e) {
      print('❌ Error: $e');
      _showErrorDialog(context, 'An unexpected error occurred.');
      return {};
    }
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

  static Future<void> deleteInvalidBetCode(String betcode) async {
    const String deleteUrl =
        "https://www.bettingtipsnet.com/ios/bookings/betcode_error_delete.php";

    try {
      final response = await http.post(
        Uri.parse(deleteUrl),
        body: {'code': betcode},
      );

      if (response.statusCode == 200) {
        print('Successfully sent delete request for invalid betcode.');
      } else {
        print('Failed to delete betcode. Status code: ${response.statusCode}');
      }
    } catch (e) {
      print('Error sending delete request: $e');
    }
  }

  static Future<List<dynamic>> fetchBasketball(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/basketball/get_basketball_tips.php";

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

  static Future<List<dynamic>> fetchBasketballResults(
    BuildContext context,
    String mDate,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/basketball/get_basketball_results.php";

    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'mDate': mDate};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded is Map && decoded['error'] == true) {
          _showErrorDialog(
            context,
            decoded['message'] ?? 'Unknown error occurred.',
          );
          return [];
        } else if (decoded is Map && decoded.containsKey('matches')) {
          return decoded['matches'] as List<dynamic>;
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
      return [];
    }
  }

  static Future<List<dynamic>> fetchTennis(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/tennis/get_tennis_tips.php";

    Uri uri = Uri.parse(baseUrl);

    // Create a map to hold your string value
    Map<String, String> data = {'pickType': pickType};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        var tip = jsonDecode(response.body);
        print(tip);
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

  static Future<List<dynamic>> fetchTennisResults(
    BuildContext context,
    String mDate,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/tennis/get_tennis_results.php";

    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'mDate': mDate};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded is Map && decoded['error'] == true) {
          _showErrorDialog(
            context,
            decoded['message'] ?? 'Unknown error occurred.',
          );
          return [];
        } else if (decoded is Map && decoded.containsKey('matches')) {
          return decoded['matches'] as List<dynamic>;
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
      return [];
    }
  }

  static Future<List<dynamic>> fetchHockey(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/hockey/get_hockey_tips.php";

    Uri uri = Uri.parse(baseUrl);

    // Create a map to hold your string value
    Map<String, String> data = {'pickType': pickType};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        var tip = jsonDecode(response.body);
        print(tip);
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

  static Future<List<dynamic>> fetchHockeyResults(
    BuildContext context,
    String mDate,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/hockey/get_hockey_results.php";

    print('dat: $mDate');
    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'mDate': mDate};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded is Map && decoded['error'] == true) {
          _showErrorDialog(
            context,
            decoded['message'] ?? 'Unknown error occurred.',
          );
          return [];
        } else if (decoded is Map && decoded.containsKey('matches')) {
          return decoded['matches'] as List<dynamic>;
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
      return [];
    }
  }

  static Future<List<dynamic>> fetchCorners(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/corners/get_corner_tips.php";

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

  static Future<List<dynamic>> fetchCornerlResults(
    BuildContext context,
    String mDate,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/corners/get_corner_results.php";

    Uri uri = Uri.parse(baseUrl);
    Map<String, String> data = {'mDate': mDate};

    try {
      final response = await http.post(uri, body: data);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded is Map && decoded['error'] == true) {
          _showErrorDialog(
            context,
            decoded['message'] ?? 'Unknown error occurred.',
          );
          return [];
        } else if (decoded is Map && decoded.containsKey('matches')) {
          return decoded['matches'] as List<dynamic>;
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
      return [];
    }
  }

  static Future<List<dynamic>> fetchPrimaTips(
    BuildContext context,
    String pickType,
  ) async {
    const String baseUrl =
        "https://www.bettingtipsnet.com/ios/onewinner/get_prima_tips.php";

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
