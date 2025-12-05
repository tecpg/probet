import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter_svg/svg.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/basketball/bb_upcoming_details.dart';
import 'package:onewinner/screens/sports/fooball/betcodes.dart';
import 'package:onewinner/screens/sports/fooball/daily2odds.dart';
import 'package:onewinner/screens/sports/fooball/upcoming_details.dart';
// Your prediction detail screen
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';

import 'package:intl/intl.dart';
import 'package:async/async.dart';

class BbUpcoming extends StatefulWidget {
  const BbUpcoming({Key? key}) : super(key: key);

  @override
  State<BbUpcoming> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends State<BbUpcoming> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List upcoming_tips = [];
  List<dynamic> filteredPicks = [];

  CancelableOperation? _fetchUpcomingOperation;

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndfetchBasketball();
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

      String pickType = 'fb_basketball';
      List<dynamic> picks = await ApiService.fetchBasketball(context, pickType);

      if (picks.isEmpty) _showMessage('No picks yet!');
      picks = picks.reversed.toList();

      List<dynamic> highRatePicks = [];

      for (var data in picks) {
        String rateString = data['rate'] ?? "0 - 0";

        List<String> rates = rateString.split(' - ');

        double homeRate = double.tryParse(rates[0].trim()) ?? 0;
        double awayRate = (rates.length > 1)
            ? double.tryParse(rates[1].trim()) ?? 0
            : 0;

        if (homeRate > 69 || awayRate > 69) {
          highRatePicks.add(data);
        }
      }

      if (mounted) {
        setState(() {
          upcoming_tips = picks.take(5).map<Map<String, String>>((item) {
            final castedItem = (item as Map).cast<String, dynamic>();
            return castedItem.map(
              (key, value) => MapEntry(key, value?.toString() ?? ''),
            );
          }).toList();

          filteredPicks = highRatePicks.take(4).toList();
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

  Future<void> _checkConnectivityAndfetchBasketball() async {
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

class MatchCardWidget extends StatelessWidget {
  final Map<String, dynamic> data;

  const MatchCardWidget({Key? key, required this.data}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    var league = data['league'];
    var fixture = data['fixtures'];
    var odd = data['odd'];
    var date = data['date'];
    var tipDescription = data['tip'];
    var flag = data['flag'].toString().toLowerCase();
    var time = data['match_time'].toString().replaceAll('GMT', '').trim();

    var score = data['score'];
    var result = data['result'];

    if (result == 'Won') {
    } else if (result == 'Lost') {
    } else {}

    List<String> scores = score.split(
      RegExp(r"\s*[:\-]\s*", caseSensitive: false),
    );

    // Assign the split parts to homeTeamScore and awayTeamScore
    String homeTeamScore = scores[0].trim();
    String awayTeamScore = scores.length > 1
        ? scores[1].replaceAll(".", "").trim()
        : '0'; // Default to '0' if score is malformed.

    // Split using a RegExp that matches any variation of "vs", case insensitive
    List<String> teams = fixture.split(
      RegExp(r" vs | VS | Vs ", caseSensitive: false),
    );

    //String tip = PredictionData.getPredictionValue(tipDescription);

    String homeTeam = teams[0].trim();
    String awayTeam = teams.length > 1
        ? teams[1].replaceAll(".", "").trim()
        : '';

    String flagString = flag;

    List<String> parts = flagString.split(' - ');

    String countryName = parts[0].trim().toUpperCase();
    String? countryCode = parts.length > 1 ? parts[1].trim() : '';

    String leagueSlug = data['league_slug'] ?? '';

    // Replace dashes with spaces, remove non-letter characters (excluding spaces), and convert to uppercase
    String cleanedSlug = leagueSlug
        .replaceAll('-', ' ') // Replace dashes with spaces
        .replaceAll(
          RegExp(r'[^a-zA-Z\s]'),
          '',
        ) // Remove everything except letters and spaces
        .toUpperCase()
        .trim();

    final String cleanSlugLower = cleanedSlug.toLowerCase();

    // Validate countryCode
    final dynamic rawCode = countryCode;

    // Check it's a String first
    final bool isValidCountryCode =
        rawCode is String && RegExp(r'^[a-zA-Z]{2}$').hasMatch(rawCode);

    // Use safely (convert to lowercase after confirming it's valid)
    final String validCountryCode = isValidCountryCode
        ? rawCode.toLowerCase()
        : '';

    String rateString = data['rate'] ?? "0 - 0";

    // Split by " - " (space-dash-space)
    List<String> rates = rateString.split(' - ');

    // Parse to int safely, fallback to 0 if parsing fails
    double homeRate_int = double.tryParse(rates[0].trim()) ?? 0;
    double awayRate_int = (rates.length > 1)
        ? double.tryParse(rates[1].trim()) ?? 0
        : 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: offbutton),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: ListTile(
          leading:
              // Circle flag
              // 🟢 Circle with SVG flag
              Container(
                width: 40,
                height: 40,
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
                            width: 44,
                            height: 44,
                            placeholderBuilder: (context) => Image.asset(
                              'assets/images/ball.png',
                              fit: BoxFit.cover,
                            ),
                          )
                        : Image.asset(
                            'assets/images/ball.png',
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
              ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: offbutton,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2.0),
                  child: Text(
                    '${capitalize(countryName)} - ${capitalize(cleanedSlug)}',
                    style: const TextStyle(
                      color: Color.fromARGB(255, 216, 216, 217),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              Text(
                homeTeam,
                style: const TextStyle(
                  color: white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                awayTeam,
                style: const TextStyle(
                  color: white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          subtitle: Row(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: offbutton,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: Text(
                    (league),
                    style: const TextStyle(
                      color: Color.fromARGB(255, 107, 174, 7),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 6),
              Container(
                decoration: const BoxDecoration(
                  color: offbutton,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: Text(
                    time,
                    style: const TextStyle(
                      color: Color.fromARGB(255, 187, 187, 187),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          trailing: Container(
            decoration: BoxDecoration(
              color: offbutton,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                tipDescription,
                style: const TextStyle(
                  color: secondary,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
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
    final leagues = grouped.keys.toList();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: CarouselSlider.builder(
        options: CarouselOptions(
          height: 140,
          autoPlay: true,
          enlargeCenterPage: false,
          viewportFraction: 0.25,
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

          final dynamic rawCode = countryCode;
          final bool isValidCountryCode =
              rawCode is String && RegExp(r'^[a-zA-Z]{2}$').hasMatch(rawCode);

          final String validCountryCode = isValidCountryCode
              ? rawCode.toLowerCase()
              : '';

          return GestureDetector(
            onTap: () {
              // 👇 Navigate to details page
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BbUpcomingDetails(
                    leagueName: league,
                    leagueTips: leagueTips,
                  ),
                ),
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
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
                              placeholderBuilder: (context) =>
                                  Image.asset('assets/images/ball.png'),
                            )
                          : Image.asset(
                              'assets/images/ball.png',
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  league,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(10),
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
          );
        },
      ),
    );
  }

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

String capitalize(String text) {
  if (text.isEmpty) return text;
  return text
      .split(' ')
      .map((word) => word[0].toUpperCase() + word.substring(1).toLowerCase())
      .join(' ');
}
