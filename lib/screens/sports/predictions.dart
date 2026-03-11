import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/color/colors.dart';
import 'dart:convert';

import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/country_code.dart' as CountryData;
import 'package:onewinner/screens/market_prediction_dart.dart';
import 'package:onewinner/screens/sports/prediction_details.dart';
import 'package:onewinner/screens/subscribe.dart';
import 'package:onewinner/subscription_manager.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';

import 'package:intl/intl.dart';
import 'package:async/async.dart';

class PredictionsScreen extends StatefulWidget {
  const PredictionsScreen({Key? key}) : super(key: key);

  @override
  State<PredictionsScreen> createState() => _PredictionsScreenState();
}

class _PredictionsScreenState extends State<PredictionsScreen> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List tips = [];
  List resultTips = [];
  CancelableOperation? _fetchMarketTipsOperation;
  CancelableOperation? _fetchMarketTipsResultsOperation;

  final DateTime startDate = DateTime.now().subtract(Duration(days: 14));
  final DateTime endDate = DateTime.now();
  DateTime _selectedDate = DateTime.now();

  bool _isInterstitialAdLoaded = false;
  InterstitialAd? _interstitialAd;
  int pastDateClickCount = 0;

  List<dynamic>? fixtures;

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndfetchMarketTips();
    _loadInterstitialAd();
  }

  @override
  void dispose() {
    _fetchMarketTipsOperation?.cancel();
    _fetchMarketTipsResultsOperation?.cancel();
    super.dispose();
  }

  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: adsUnits.IntertistialAd, // Replace with your Ad Unit ID
      request: AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) {
          setState(() {
            _interstitialAd = ad;
            _isInterstitialAdLoaded = true;
          });
        },
        onAdFailedToLoad: (LoadAdError error) {
          print('Failed to load an interstitial ad: ${error.message}');
          _isInterstitialAdLoaded = false;
          // Optionally, retry loading the ad with a delay
        },
      ),
    );
  }

  void _showInterstitialAd() {
    // 🔒 Do NOT show ads for subscribed users
    if (SubscriptionManager.subscriptionStatus.value) {
      debugPrint('User subscribed – skipping interstitial ad');
      return;
    }

    if (_isInterstitialAdLoaded && _interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (Ad ad) {
          ad.dispose();
          _loadInterstitialAd(); // preload next ad
        },
        onAdFailedToShowFullScreenContent: (Ad ad, AdError error) {
          debugPrint('Interstitial failed to show: $error');
          ad.dispose();
          _loadInterstitialAd();
        },
      );

      _interstitialAd!.show();
      _interstitialAd = null; // clear reference after showing
    } else {
      debugPrint('Interstitial not loaded yet');
    }
  }

  Future<void> fetchMarketTips() async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }

      List<dynamic> picks = await ApiService.fetchPrimaTips(context);

      if (picks.isEmpty) _showMessage('No picks yet!');
      picks = picks.reversed.toList();
      print(picks);

      if (mounted) {
        setState(() {
          tips = picks;
          _isLoading = false;
        });
      }
    } catch (e) {
      _handleError(e, tips);
    }
  }

  Future<void> fetchTipResults(String mDate) async {
    print(mDate);
    try {
      setState(() {
        _isLoading = true;
      });
      String pick = 'prima_tips';
      List<dynamic> pickResults = await ApiService.fetchPrimaTipsResults(
        context,
        mDate,
        pick,
      );

      if (pickResults.isEmpty) _showMessage('No pick results yet!');
      if (mounted) {
        setState(() {
          resultTips = pickResults;
          _isLoading = false;
        });
      }
    } catch (e) {
      _handleError(e, resultTips);
    }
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

  Future<void> _checkConnectivityAndfetchMarketTips() async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchMarketTipsOperation = CancelableOperation.fromFuture(
        fetchMarketTips(),
      );
    } else {
      _showMessage("No internet connection");
    }
  }

  Future<void> _checkConnectivityAndfetchMarketTipsResults(String mDate) async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchMarketTipsResultsOperation = CancelableOperation.fromFuture(
        fetchTipResults(mDate),
      );
    } else {
      _showMessage("No internet connection");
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

  bool _isSameDay(DateTime date1, DateTime date2) {
    return DateTime(
      date1.year,
      date1.month,
      date1.day,
    ).isAtSameMomentAs(DateTime(date2.year, date2.month, date2.day));
  }

  void _onSelectedDateChange(DateTime? date) async {
    if (date == null) return;

    final String formattedDate = DateFormat('yyyy-MM-dd').format(date);

    bool isToday = _isSameDay(date, DateTime.now());
    bool isPastDate = date.isBefore(
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
    );

    // -------------------------
    // Count past-date clicks
    // -------------------------
    if (isPastDate) {
      pastDateClickCount++;

      if (pastDateClickCount >= 3) {
        _showInterstitialAd();
        pastDateClickCount = 0; // Reset counter
      }
    }
    // -------------------------

    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _selectedDate = date;
      });

      if (isToday) {
        _checkConnectivityAndfetchMarketTips();
      } else {
        _checkConnectivityAndfetchMarketTipsResults(formattedDate);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primary,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF122E1D), primary],
            ),
          ),
        ),
        title: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.all(4.0),
            child: Image.asset('assets/images/pro.png', width: 50, height: 20),
          ),
        ),
        actions: [
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => SubscriptionScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/unlock.png',
                      width: 16,
                      height: 20,
                    ),
                    const SizedBox(width: 8),
                    Container(height: 20, width: 1, color: Color(0xFF52626E)),
                    const SizedBox(width: 8),
                    const Text(
                      'Unlock All Tips',
                      style: TextStyle(color: white, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      body: Column(
        children: [
          // Date Picker
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: FlutterDatePickerTimeline(
              itemHeight: 40,
              unselectedItemWidth: 50,
              itemRadius: 8,
              unselectedItemBackgroundColor: offbutton,
              selectedItemBackgroundColor: secondary,
              startDate: startDate,
              endDate: endDate,
              initialSelectedDate: _selectedDate,
              selectedItemTextStyle: const TextStyle(
                color: primary,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              unselectedItemTextStyle: const TextStyle(
                color: white_100,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
              onSelectedDateChange: _onSelectedDateChange,
            ),
          ),

          const SizedBox(height: 10),

          // Main content area
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 15, // Adjust size (default is 10)
                      color: secondary, // Optional: color for iOS 17+
                    ),
                  )
                : (tips.isEmpty && resultTips.isEmpty)
                ? const Center(
                    child: Text(
                      "No tips available yet for the selected date.",
                      style: TextStyle(
                        color: Color.fromARGB(255, 192, 190, 190),
                        fontSize: 16,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8.0),
                    itemCount: _isSameDay(_selectedDate, DateTime.now())
                        ? tips.length
                        : resultTips.length,
                    itemBuilder: (context, index) {
                      return _isSameDay(_selectedDate, DateTime.now())
                          ? getMarketTips(context, tips[index], 'football.png')
                          : getMarketTipResults(
                              context,
                              resultTips[index],
                              'football.png',
                            );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

Widget getMarketTips(
  BuildContext context,
  Map<String, dynamic> data,
  String sport,
) {
  var odd = data['odd'];
  var time = data['match_time'].toString().replaceAll('GMT', '').trim();

  String homeTeam = data['home_team'] ?? '';
  String awayTeam = data['away_team'] ?? '';

  String homeLogo = data['home_logo'] ?? '';
  String awayLogo = data['away_logo'] ?? '';

  String leagueLogo = data['league_logo'] ?? '';

  return InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PredictionDetails(data: data, sport: sport),
        ),
      );
    },
    child: Card(
      color: const Color.fromARGB(179, 11, 37, 56),
      elevation: 0,
      clipBehavior: Clip.hardEdge,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        child: Row(
          children: [
            /// HOME TEAM
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _teamLogo(homeLogo),
                  const SizedBox(height: 6),
                  Text(
                    homeTeam,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: white_100, fontSize: 13),
                  ),
                ],
              ),
            ),

            /// TIME + ODD
            Column(
              children: [
                Text(
                  time,
                  style: const TextStyle(
                    color: white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 3,
                    horizontal: 8,
                  ),
                  child: Text(
                    odd,
                    style: const TextStyle(
                      color: secondary,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            /// AWAY TEAM
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _teamLogo(awayLogo),
                  const SizedBox(height: 6),
                  Text(
                    awayTeam,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: white_100, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget getMarketTipResults(
  BuildContext context,
  Map<String, dynamic> data,
  String sport,
) {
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

  String tip = PredictionData.getPredictionValue(tipDescription);

  String homeTeam = teams[0].trim();
  String awayTeam = teams.length > 1 ? teams[1].replaceAll(".", "").trim() : '';

  String flagString = flag;

  List<String> parts = flagString.split(' - ');

  var country = league.split('-').first.trim();
  String? countryCode = CountryData.getCountryCodeByName(country);

  return Card(
    color: const Color.fromARGB(179, 11, 37, 56),
    elevation: 0,
    clipBehavior: Clip.hardEdge,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🏀 Left Column (icon + date)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                time,
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
            ],
          ),

          // 🔹 Vertical Divider
          Container(
            width: 1.5,
            height: 80,
            margin: const EdgeInsets.symmetric(horizontal: 8.0),
            color: const Color.fromARGB(255, 32, 62, 86),
          ),

          // ⚽ Main Content (Country • League + Teams + Tip)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 6.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🏳️ Country & League
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 🟢 Circle with SVG flag
                      Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [primaryGradient, secondaryGradient],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: ClipOval(
                          child: countryCode != null && countryCode.isNotEmpty
                              ? SvgPicture.network(
                                  'https://flagcdn.com/${countryCode}.svg',
                                  width: 16,
                                  height: 16,
                                  fit: BoxFit.cover,
                                  placeholderBuilder: (context) => Image.asset(
                                    'assets/images/${sport}',
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Image.asset(
                                  'assets/images/football.png',
                                  width: 18,
                                  height: 18,
                                  fit: BoxFit.contain,
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          league,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color.fromARGB(255, 216, 216, 217),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // 🏟 Home + Away + Tip Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 🏠 Home & Away Teams
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homeTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              awayTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(1),
                              child: Row(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        "Prediction:",
                                        style: const TextStyle(
                                          color: secondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        tip,
                                        style: const TextStyle(
                                          color: white_100,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        odd,
                                        style: const TextStyle(
                                          color: white_100,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 🎯 TipDescription at Extreme Right
                      Row(
                        children: [
                          Column(
                            children: [
                              Text(
                                homeTeamScore,
                                style: const TextStyle(
                                  color: Color.fromARGB(255, 62, 114, 150),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                awayTeamScore,
                                style: const TextStyle(
                                  color: Color.fromARGB(255, 62, 114, 150),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Icon(
                            result == 'Won'
                                ? Icons
                                      .check // ✅ Icon for Won
                                : result == 'Lost'
                                ? Icons
                                      .close // ❌ Icon for Lost
                                : Icons
                                      .help_outline, // ❔ Default for others/unknown
                            size: 18,
                            color: result == 'Won'
                                ? const Color.fromARGB(
                                    255,
                                    44,
                                    245,
                                    91,
                                  ) // Green for Won
                                : result == 'Lost'
                                ? const Color.fromARGB(
                                    255,
                                    245,
                                    44,
                                    44,
                                  ) // Red for Lost
                                : Colors.grey, // Grey for pending/unknown
                          ),
                          SizedBox(width: 8),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

String formatDate(String rawDate) {
  try {
    final parsedDate = DateFormat("dd-MM-yyyy").parse(rawDate);
    final now = DateTime.now();

    // Otherwise format as: 5 Oct 2025
    return DateFormat("d MMM").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}

String formatDate2(String rawDate) {
  try {
    final parsedDate = DateFormat("dd-MM-yyyy").parse(rawDate);

    // Otherwise format as: 5 Oct 2025
    return DateFormat("d MMM yyyy").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}

Widget _teamLogo(String logoUrl) {
  if (logoUrl.isEmpty) {
    return const SizedBox(width: 18, height: 18);
  }

  return Image.network(
    logoUrl,
    width: 32,
    height: 32,
    fit: BoxFit.contain,
    errorBuilder: (context, error, stackTrace) {
      return const Icon(Icons.shield, size: 16, color: white_100);
    },
  );
}
