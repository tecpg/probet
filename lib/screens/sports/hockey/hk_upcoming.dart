import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter_svg/svg.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
// Your prediction detail screen
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';

import 'package:intl/intl.dart';
import 'package:async/async.dart';
import 'package:onewinner/screens/sports/basketball/bb_upcoming.dart';
import 'package:onewinner/screens/sports/hockey/hk_upcoming_details.dart';

class HkUpcoming extends StatefulWidget {
  const HkUpcoming({Key? key}) : super(key: key);

  @override
  State<HkUpcoming> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends State<HkUpcoming> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List upcoming_tips = [];
  List<dynamic> filteredPicks = [];

  CancelableOperation? _fetchUpcomingOperation;

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndfetchHockey();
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

      String pickType = 'fb_hockey';
      List<dynamic> picks = await ApiService.fetchHockey(context, pickType);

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

  Future<void> _checkConnectivityAndfetchHockey() async {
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

              // 🏷️ Section Title
              const Padding(
                padding: EdgeInsets.only(top: 0, bottom: 12, left: 16),
                child: Text(
                  'Top Picks',
                  style: TextStyle(
                    color: white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              // 🧩 List of Matches
              ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                physics:
                    const NeverScrollableScrollPhysics(), // Disable inner scroll
                shrinkWrap: true, // Fit inside the scroll view
                itemCount: filteredPicks.length,
                itemBuilder: (context, index) {
                  final match = filteredPicks[index];
                  return MatchCardWidget(data: match);
                },
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
// Dummy gradient colors — you can replace with your theme

class UpcomingCarousel extends StatelessWidget {
  final List<dynamic> upcomingTips;

  const UpcomingCarousel({super.key, required this.upcomingTips});

  @override
  Widget build(BuildContext context) {
    for (var tip in upcomingTips) {
      print(tip['league']);
      print(tip['fixtures']);
      print(tip['odd']);
    }

    final grouped = groupByLeague(upcomingTips);
    final leagues = grouped.keys.toList();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: CarouselSlider.builder(
        options: CarouselOptions(
          height: 120,
          autoPlay: true,
          enlargeCenterPage: true, // 👈 disable zoom effect
          viewportFraction: 0.50, // 👈 tighter spacing between items
          autoPlayInterval: const Duration(seconds: 3),
        ),
        itemCount: leagues.length,
        itemBuilder: (context, index, _) {
          final league = leagues[index];
          final leagueTips = grouped[league]!;
          final firstTip = leagueTips.first;

          String flagString = firstTip['flag'] ?? "";

          List<String> parts = flagString.split(' - ');

          String countryName = parts[0].trim();
          String? countryCode = parts.length > 1 ? parts[1].trim() : '';

          // Validate countryCode
          final dynamic rawCode = countryCode;

          // Check it's a String first
          final bool isValidCountryCode =
              rawCode is String && RegExp(r'^[a-zA-Z]{2}$').hasMatch(rawCode);

          // Use safely (convert to lowercase after confirming it's valid)
          final String validCountryCode = isValidCountryCode
              ? rawCode.toLowerCase()
              : '';

          return GestureDetector(
            onTap: () {
              // 👇 Navigate to details page
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => HkUpcomingDetails(
                    leagueName: league,
                    leagueTips: leagueTips,
                  ),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color.fromARGB(128, 46, 89, 3),
                    Color.fromARGB(120, 22, 72, 111),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    // Circle flag
                    // 🟢 Circle with SVG flag
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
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
                            padding: const EdgeInsets.all(4.0),
                            child: ClipOval(
                              child: isValidCountryCode
                                  ? SvgPicture.network(
                                      'https://flagcdn.com/${validCountryCode}.svg',
                                      fit: BoxFit.cover,
                                      width: 48,
                                      height: 48,
                                      placeholderBuilder: (context) =>
                                          Image.asset(
                                            'assets/images/hockey.png',
                                            fit: BoxFit.cover,
                                          ),
                                    )
                                  : Image.asset(
                                      'assets/images/hockey.png',
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Image.asset(
                              'assets/images/hockey.png',
                              fit: BoxFit.cover,
                              width: 24,
                            ),
                            SizedBox(width: 6),
                            Container(
                              decoration: const BoxDecoration(
                                color: offbutton,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(10),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 1,
                                ),
                                child: Text(
                                  "${leagueTips.length} ${leagueTips.length > 1 ? 'games' : 'game'}",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          league,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Helper to fix missing flag strings
  static String getFlagUrl(String flag) {
    // Example input: "Australia - au" → extract "au"
    final parts = flag.split('-');
    if (parts.length > 1) {
      final code = parts.last.trim().toLowerCase();
      return "https://flagcdn.com/w80/$code.png";
    }
    return 'https://via.placeholder.com/100';
  }

  Map<String, List<Map<String, dynamic>>> groupByLeague(List<dynamic> tips) {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var tip in tips) {
      final league = (tip['flag'] ?? 'Unknown League').toString();
      if (!grouped.containsKey(league)) {
        grouped[league] = [];
      }
      grouped[league]!.add(Map<String, dynamic>.from(tip));
    }
    return grouped;
  }

  // 🏳️ Extract country code (e.g., "Kazakhstan - kz" → "kz")
  String? extractCountryCode(String? flag) {
    if (flag == null || flag.isEmpty) return null;
    final parts = flag.split('-');
    if (parts.length > 1) {
      return parts.last.trim().toLowerCase();
    }
    return null;
  }
}
