import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter_svg/svg.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';

import 'package:intl/intl.dart';
import 'package:async/async.dart';

class TnUpcoming extends StatefulWidget {
  const TnUpcoming({Key? key}) : super(key: key);

  @override
  State<TnUpcoming> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends State<TnUpcoming> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List<dynamic> upcoming_tips = [];
  List<dynamic> filteredPicks = [];

  CancelableOperation? _fetchUpcomingOperation;

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndfetchTennis();
  }

  @override
  void dispose() {
    _fetchUpcomingOperation?.cancel();
    super.dispose();
  }

  Future<void> fetchUpcoming() async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }

      String pickType = 'fb_tennis';
      List<dynamic> picks = await ApiService.fetchTennis(context, pickType);

      if (picks.isEmpty) _showMessage('No picks yet!');
      picks = picks.reversed.toList();

      // ✅ Create a separate list for high-rate picks
      List<dynamic> highRatePicks = [];

      for (var data in picks) {
        String rateString = data['rate'] ?? "0 - 0";

        // Split by " - "
        List<String> rates = rateString.split(' - ');

        // Parse safely
        double homeRate = double.tryParse(rates[0].trim()) ?? 0;
        double awayRate = (rates.length > 1)
            ? double.tryParse(rates[1].trim()) ?? 0
            : 0;

        // ✅ Only add picks where either rate > 69
        if (homeRate > 69 || awayRate > 69) {
          highRatePicks.add(data);
        }
      }

      if (mounted) {
        setState(() {
          upcoming_tips = picks.take(50).map<Map<String, String>>((item) {
            final castedItem = (item as Map).cast<String, dynamic>();
            return castedItem.map(
              (key, value) => MapEntry(key, value?.toString() ?? ''),
            );
          }).toList(); // all picks
          print(upcoming_tips);
          filteredPicks = highRatePicks; // high rate picks
          _isLoading = false;
        });
      }

      print("🎯 High rate picks: ${highRatePicks.length}");
    } catch (e) {
      _handleError(e, upcoming_tips);
    }
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: white)),
        backgroundColor: Colors.red,
      ),
    );
  }

  void _handleError(dynamic e, List list) {
    _showMessage('Network error');
    if (mounted) {
      setState(() {
        list.clear();
        _isLoading = false;
      });
    }
  }

  Future<void> _checkConnectivityAndfetchTennis() async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchUpcomingOperation = CancelableOperation.fromFuture(fetchUpcoming());
    } else {
      _showMessage("No internet connection");
    }
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Group data by league

    return Container(
      color: primary,
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _isLoading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: CupertinoActivityIndicator(
                            radius: 15, // Adjust size (default is 10)
                            color: secondary, // Optional: color for iOS 17+
                          ),
                        ),
                      )
                    : (upcoming_tips.isEmpty)
                    ? const Center(
                        child: Text(
                          "No tips available.",
                          style: TextStyle(
                            color: Color.fromARGB(255, 192, 190, 190),
                            fontSize: 16,
                          ),
                        ),
                      )
                    : UpcomingCarousel(upcomingTips: upcoming_tips),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class UpcomingCarousel extends StatelessWidget {
  final List<dynamic> upcomingTips;

  const UpcomingCarousel({super.key, required this.upcomingTips});

  @override
  Widget build(BuildContext context) {
    final grouped = groupByLeague(upcomingTips);

    return Column(
      children: grouped.entries.map((entry) {
        final league = entry.key;
        final leagueTips = entry.value;
        final firstTip = leagueTips.first;

        // Handle flag parsing
        String flagString = firstTip['flag'] ?? "";
        List<String> parts = flagString.split(' - ');
        String countryName = parts[0].trim();
        String? countryCode = parts.length > 1 ? parts[1].trim() : '';

        final bool isValidCountryCode =
            countryCode != null &&
            RegExp(r'^[a-zA-Z]{2}$').hasMatch(countryCode);

        final String validCountryCode = isValidCountryCode
            ? countryCode!.toLowerCase()
            : '';

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: offbutton),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(
                dividerColor:
                    Colors.transparent, // remove ExpansionTile divider
              ),
              child: ExpansionTile(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                collapsedShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                initiallyExpanded: false,
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                childrenPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                iconColor: secondary,
                collapsedIconColor: secondary,

                // 🏆 League Header
                title: Row(
                  children: [
                    // Circle flag
                    Container(
                      width: 50,
                      height: 50,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [primaryGradient, secondaryGradient],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: ClipOval(
                          child: isValidCountryCode
                              ? SvgPicture.network(
                                  'https://flagcdn.com/${validCountryCode}.svg',
                                  fit: BoxFit.cover,
                                  width: 46,
                                  height: 46,
                                  placeholderBuilder: (context) => Image.asset(
                                    'assets/images/tennis.png',
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Image.asset(
                                  'assets/images/tennis.png',
                                  fit: BoxFit.cover,
                                ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        league,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: offbutton,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        "${leagueTips.length} ${leagueTips.length > 1 ? 'games' : 'game'}",
                        style: const TextStyle(
                          color: secondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),

                // ⚽ Collapsible content (matches)
                children: leagueTips.map((tip) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Container(
                      decoration: BoxDecoration(
                        color: offbutton,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            // 🏟️ Fixture info
                            Expanded(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 0,
                                ),
                                leading: const Icon(
                                  Icons.sports_tennis,
                                  color: secondary,
                                  size: 22,
                                ),
                                title: Text(
                                  "${tip['fixtures'] ?? ''}",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  "Prediction: ${tip['tip'] ?? ''}  |  ${tip['score'] ?? ''}",
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: Text(
                                  tip['match_time'] ?? '',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),

                            // 🕒 Match time
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 🧩 Group list items by league name
  Map<String, List<Map<String, dynamic>>> groupByLeague(List<dynamic> tips) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var tip in tips) {
      final league = (tip['league'] ?? 'Unknown League').toString();
      grouped.putIfAbsent(league, () => []);
      grouped[league]!.add(Map<String, dynamic>.from(tip));
    }
    return grouped;
  }
}
