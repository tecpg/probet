import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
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
    BuildContext context, {
    bool forceRefresh = false,
  }) async {
    var box = Hive.box('fixturesBox');
    final String key = 'today';

    // Helper function to get cached data
    List<Map<String, dynamic>>? getCachedData() {
      if (box.containsKey(key)) {
        List<dynamic> cached = box.get(key);
        if (cached.isNotEmpty) {
          List<Map<String, dynamic>> fixtures = cached
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();
          _markNearLive(fixtures);
          return fixtures;
        }
      }
      return null;
    }

    // ✅ FORCE REFRESH: Clear cache if requested
    if (forceRefresh && box.containsKey(key)) {
      await box.delete(key);
      print('🗑 Today\'s fixtures cache cleared (force refresh)');
    }

    // ✅ Check for network connectivity first
    final connectivityResult = await Connectivity().checkConnectivity();
    final bool hasNetwork = connectivityResult != ConnectivityResult.none;

    // If no network connection, return cached data immediately (unless force refresh with no cache)
    if (!hasNetwork) {
      final cachedData = getCachedData();
      if (cachedData != null) {
        print('📡 No network connection - using cached data for today');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No internet connection. Showing cached data.'),
              duration: Duration(seconds: 2),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return cachedData;
      } else {
        // No network AND no cached data
        if (context.mounted) {
          _showErrorDialog(
            context,
            'No internet connection and no cached data available.',
          );
        }
        return [];
      }
    }

    // ✅ RETURN CACHE if available, not forcing refresh, and has network (we'll fetch in background)
    if (!forceRefresh && box.containsKey(key)) {
      print('📦 Cache hit for today\'s fixtures');
      final cachedData = getCachedData();
      if (cachedData != null) {
        // Optionally fetch fresh data in background for next time
        _fetchAndUpdateInBackground(context, key);
        return cachedData;
      }
    }

    // Has network connection - proceed with API fetch
    final String url = "${ApiConfig.baseUrl}/fixtures/today";
    Uri uri = Uri.parse(url);

    try {
      final response = await http
          .get(uri)
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              print('⚠️ API request timeout');
              return http.Response('Request timeout', 408);
            },
          );

      if (response.statusCode == 200) {
        var decoded = jsonDecode(response.body);

        if (decoded is Map && decoded.containsKey('error')) {
          // API returned error - fallback to cache
          final cachedData = getCachedData();
          if (cachedData != null) {
            print('⚠️ API returned error, using cached data for today');
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    decoded['error'] ?? 'API error. Showing cached data.',
                  ),
                  duration: const Duration(seconds: 2),
                  backgroundColor: Colors.orange,
                ),
              );
            }
            return cachedData;
          } else {
            if (context.mounted) {
              _showErrorDialog(
                context,
                decoded['error'] ?? 'Unknown error occurred.',
              );
            }
            return [];
          }
        } else if (decoded is List) {
          // Check if the list is empty (no tips/data)
          if (decoded.isEmpty) {
            final cachedData = getCachedData();
            if (cachedData != null) {
              print('⚠️ No tips/data from API, using cached data for today');
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'No new data available. Showing cached data.',
                    ),
                    duration: Duration(seconds: 2),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
              return cachedData;
            } else {
              if (context.mounted) {
                _showErrorDialog(context, 'No fixtures available for today.');
              }
              return [];
            }
          }

          // Success - convert and cache new data
          List<Map<String, dynamic>> fixtures = decoded
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();

          _markNearLive(fixtures);

          // Cache the new data
          await box.put(key, fixtures);
          print('📦 New data cached for today (${fixtures.length} items)');

          // Show success message on force refresh
          if (forceRefresh && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Data refreshed successfully!'),
                duration: Duration(seconds: 2),
                backgroundColor: Colors.green,
              ),
            );
          }

          return fixtures;
        } else {
          // Unexpected format - return cached if available
          final cachedData = getCachedData();
          if (cachedData != null) {
            print('⚠️ Unexpected response format, using cached data for today');
            return cachedData;
          } else {
            if (context.mounted) {
              _showErrorDialog(context, 'Unexpected response format.');
            }
            return [];
          }
        }
      } else {
        // HTTP error - return cached if available
        final cachedData = getCachedData();
        if (cachedData != null) {
          print(
            '⚠️ HTTP ${response.statusCode} error, using cached data for today',
          );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Server error (${response.statusCode}). Showing cached data.',
                ),
                duration: const Duration(seconds: 2),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return cachedData;
        } else {
          if (context.mounted) {
            _showErrorDialog(
              context,
              'Failed to fetch tips. Please try again later.',
            );
          }
          return [];
        }
      }
    } catch (e) {
      // Network/connection error during fetch - return cached if available
      final cachedData = getCachedData();
      if (cachedData != null) {
        print('⚠️ Network error during fetch: using cached data for today');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Network error. Showing cached data.'),
              duration: Duration(seconds: 2),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return cachedData;
      } else {
        if (context.mounted) {
          _showErrorDialog(context, 'An error occurred');
        }
        print({'error': e.toString()});
        return [];
      }
    }
  }

  // Optional: Background fetch to keep cache fresh without blocking UI
  static Future<void> _fetchAndUpdateInBackground(
    BuildContext context,
    String key,
  ) async {
    try {
      final box = Hive.box('fixturesBox');
      final String url = "${ApiConfig.baseUrl}/fixtures/today";

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        var decoded = jsonDecode(response.body);
        if (decoded is List && decoded.isNotEmpty) {
          List<Map<String, dynamic>> fixtures = decoded
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();
          _markNearLive(fixtures);
          await box.put(key, fixtures);
          print('📦 Background cache update completed');
        }
      }
    } catch (e) {
      print('⚠️ Background cache update failed: $e');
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

      _showErrorDialog(context, 'Server error. Please try again');
      return [];
    } catch (e) {
      _showErrorDialog(context, 'Network error. Please try again');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchVipTips(
    BuildContext context, {
    bool forceRefresh = false,
  }) async {
    var box = Hive.box('fixturesBox');

    final today = DateTime.now().toIso8601String().split('T')[0];
    final String key = 'vip_$today';
    final String timestampKey = 'vip_${today}_timestamp';

    // Optional: Cache expiry (e.g., 1 hour for VIP tips)
    const cacheExpiryMinutes = 60;

    bool isCacheExpired() {
      if (!box.containsKey(timestampKey)) return true;
      final timestamp = box.get(timestampKey) as int;
      final expiryTime = Duration(minutes: cacheExpiryMinutes);
      return DateTime.now().millisecondsSinceEpoch - timestamp >
          expiryTime.inMilliseconds;
    }

    // ✅ FORCE REFRESH: Clear cache if requested
    if (forceRefresh) {
      if (box.containsKey(key)) {
        await box.delete(key);
        await box.delete(timestampKey);
        print('🗑 VIP cache cleared for $today (force refresh)');
      }
    }

    // ✅ RETURN CACHE if available, not expired, and not forcing refresh
    if (!forceRefresh && box.containsKey(key) && !isCacheExpired()) {
      print('📦 Cache hit for VIP $today (fresh)');
      List<dynamic> cached = box.get(key);
      return cached
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    // If cache exists but expired, log it
    if (box.containsKey(key) && isCacheExpired()) {
      print('⚠️ VIP cache expired for $today, fetching fresh data');
    }

    // ✅ FETCH FROM NETWORK
    final String url = "${ApiConfig.baseUrl}/fixtures/vip";

    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              print('⚠️ VIP API request timeout');
              return http.Response('Request timeout', 408);
            },
          );

      if (response.statusCode == 200) {
        var decoded = jsonDecode(response.body);

        if (decoded is List) {
          List<Map<String, dynamic>> vip = decoded
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();

          // Cache the new data with timestamp
          if (vip.isNotEmpty) {
            await box.put(key, vip);
            await box.put(timestampKey, DateTime.now().millisecondsSinceEpoch);
            print('📦 New VIP cached for $today (${vip.length} items)');
          } else {
            print('⚠️ VIP API returned empty list');

            // If we got empty data but have expired cache, keep the expired cache
            if (box.containsKey(key)) {
              print(
                '🔄 Keeping existing (expired) cache due to empty response',
              );
              List<dynamic> cached = box.get(key);
              return cached
                  .map<Map<String, dynamic>>(
                    (e) => Map<String, dynamic>.from(e),
                  )
                  .toList();
            }
          }

          return vip;
        }

        _showErrorDialog(context, 'Unexpected VIP response format.');

        // On error, return existing cache (even if expired) rather than empty
        if (box.containsKey(key)) {
          print('🔄 Error during fetch, using cached data (may be expired)');
          List<dynamic> cached = box.get(key);
          return cached
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();
        }

        return [];
      }

      _showErrorDialog(context, 'Failed to fetch VIP tips.');

      // On HTTP error, return existing cache
      if (box.containsKey(key)) {
        print('🔄 HTTP error, using cached data');
        List<dynamic> cached = box.get(key);
        return cached
            .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      return [];
    } catch (e) {
      print('❌ VIP fetch error: $e');
      _showErrorDialog(context, 'Network error fetching VIP.');

      // On network error, return existing cache
      if (box.containsKey(key)) {
        print('🔄 Network error, using cached data');
        List<dynamic> cached = box.get(key);
        return cached
            .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchVipHistory(
    BuildContext context,
  ) async {
    var box = Hive.box('fixturesBox');
    const String key = 'vip_history';

    final now = DateTime.now();
    List<Map<String, dynamic>> cachedData = [];

    // ✅ LOAD CACHE
    if (box.containsKey(key)) {
      final raw = box.get(key);

      if (raw is Map) {
        final cached = Map<String, dynamic>.from(raw);
        List<dynamic> data = cached["data"] ?? [];
        cachedData = _parseVipHistoryData(data);
        print('📦 Using cached VIP history');
      }
    }

    final String url = "${ApiConfig.baseUrl}/fixtures/vip-history";

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        var decoded = jsonDecode(response.body);

        if (decoded is List) {
          List<Map<String, dynamic>> fresh = _parseVipHistoryData(decoded);

          // ✅ UPDATE CACHE
          box.put(key, {"data": fresh, "time": now.toIso8601String()});

          print('🔥 VIP history refreshed from API');

          return fresh;
        }
      }
    } catch (e) {
      print("⚠️ API failed, using cache: $e");
    }

    // 🔥 FALLBACK → cache
    return cachedData;
  }

  // Helper function to parse VIP history data
  static List<Map<String, dynamic>> _parseVipHistoryData(
    List<dynamic> rawData,
  ) {
    return rawData.map<Map<String, dynamic>>((group) {
      final Map<String, dynamic> parsedGroup = {};

      // Parse date
      parsedGroup['date'] = group['date']?.toString() ?? '';

      // Parse fixtures
      final fixturesRaw = group['fixtures'];
      List<Map<String, dynamic>> parsedFixtures = [];

      if (fixturesRaw is List) {
        for (var fixture in fixturesRaw) {
          if (fixture is Map) {
            // If it's already a Map
            parsedFixtures.add(Map<String, dynamic>.from(fixture));
          } else if (fixture is String) {
            // Parse the string format
            final parsed = _parseFixtureString(fixture);
            if (parsed.isNotEmpty) {
              parsedFixtures.add(parsed);
            }
          }
        }
      }

      parsedGroup['fixtures'] = parsedFixtures;

      return parsedGroup;
    }).toList();
  }

  // Helper function to parse the weird string format
  static Map<String, dynamic> _parseFixtureString(String str) {
    final Map<String, dynamic> result = {};

    // Pattern to match key=value or key='value'
    final regex = RegExp(r"(\w+)=(?:'([^']*)'|([^,\]\s]+))");

    final matches = regex.allMatches(str);

    for (final match in matches) {
      final key = match.group(1);
      final value = match.group(2) ?? match.group(3);

      if (key != null && value != null) {
        // Handle special values
        if (value == 'True') {
          result[key] = true;
        } else if (value == 'False') {
          result[key] = false;
        } else if (value == 'None' || value == 'null') {
          result[key] = null;
        } else if (key == 'fixture_id') {
          result[key] = int.tryParse(value) ?? 0;
        } else if (key == 'home_score' || key == 'away_score') {
          result[key] = int.tryParse(value);
        } else if (double.tryParse(value) != null) {
          result[key] = double.parse(value);
        } else {
          result[key] = value;
        }
      }
    }

    return result;
  }
}
