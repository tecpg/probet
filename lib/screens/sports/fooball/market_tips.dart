import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import 'package:async/async.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/screens/market_prediction_dart.dart';

class MarketTips extends StatefulWidget {
  final String matchTitle;
  final String pickType;

  const MarketTips({
    super.key,
    required this.matchTitle,
    required this.pickType,
  });

  @override
  State<MarketTips> createState() => _MarketTipsState();
}

class _MarketTipsState extends State<MarketTips> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List tips = [];
  List resultTips = [];
  CancelableOperation? _fetchMarketTipsOperation;
  CancelableOperation? _fetchMarketTipsResultsOperation;

  final DateTime startDate = DateTime.now().subtract(Duration(days: 14));
  final DateTime endDate = DateTime.now();
  DateTime _selectedDate = DateTime.now();
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;
  bool _isInterstitialAdLoaded = false;
  InterstitialAd? _interstitialAd;
  int pastDateClickCount = 0;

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAdaptiveBanner(); // Now calling it in didChangeDependencies
  }

  Future<void> _loadAdaptiveBanner() async {
    // Get the current screen width and use it for adaptive ad size
    final AnchoredAdaptiveBannerAdSize? adaptiveBannerSize =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
          MediaQuery.of(context).size.width.toInt(),
        );

    if (adaptiveBannerSize != null) {
      _bannerAd = BannerAd(
        adUnitId: adsUnits.BannerAd,
        size: adaptiveBannerSize, // Use the adaptive size
        request: AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (Ad ad) {
            if (mounted) {
              setState(() {
                _isBannerAdLoaded = true;
              });
            }
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            print('BannerAd failed to load: $error');
            ad.dispose();
          },
        ),
      )..load();
    } else {
      print('Failed to get adaptive banner size');
    }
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
    if (_isInterstitialAdLoaded) {
      _interstitialAd?.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (Ad ad) {
          ad.dispose();
          _loadInterstitialAd(); // Optionally, load another ad
        },
        onAdFailedToShowFullScreenContent: (Ad ad, AdError error) {
          ad.dispose();
          _loadInterstitialAd(); // Optionally, load another ad
        },
      );
      _interstitialAd?.show();
      _interstitialAd = null; // Dispose of the ad after showing it
    }
  }

  Future<void> fetchMarketTips() async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }

      String pick = widget.pickType;
      print(pick);

      List<dynamic> picks = await ApiService.fetchMarketTips(context, pick);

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
      String pick = widget.pickType;
      List<dynamic> pickResults = await ApiService.fetchMarketTipsResult(
        context,
        pick,
        mDate,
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
        title: Text(
          widget.matchTitle,
          style: TextStyle(color: white, fontSize: 16),
        ),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: CircleAvatar(
              radius: 25,
              backgroundColor: const Color.fromARGB(0, 22, 45, 62),
              child: Center(
                child: SvgPicture.asset(
                  'assets/images/arrow_back.svg',
                  width: 16,
                  height: 12,
                  colorFilter: const ColorFilter.mode(
                    white_100,
                    BlendMode.srcIn, // to colorize SVG
                  ),
                ),
              ),
            ),
          ),
        ),
      ),

      backgroundColor: primary,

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
          if (_isBannerAdLoaded)
            Container(
              height: _bannerAd!.size.height.toDouble(),
              width: _bannerAd!.size.width.toDouble(),
              color: Colors.transparent,
              child: AdWidget(ad: _bannerAd!),
            ),
          SizedBox(height: 8),
        ],
      ),
    );
  }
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

  String countryName = parts[0].trim().toUpperCase();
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

  final bool isEuro = cleanSlugLower.contains('euro');
  final bool isAsia = cleanSlugLower.contains('asia');
  String rateString = data['rate'] ?? "0 - 0";

  // Split by " - " (space-dash-space)
  List<String> rates = rateString.split(' - ');

  // Parse to int safely, fallback to 0 if parsing fails
  double homeRate_int = double.tryParse(rates[0].trim()) ?? 0;
  double awayRate_int = (rates.length > 1)
      ? double.tryParse(rates[1].trim()) ?? 0
      : 0;

  // Determine the image widget to show
  Widget flagWidget;

  if (isEuro) {
    flagWidget = Image.asset(
      'assets/images/euro.jpg', // <- your custom Euro image
      width: 16,
      height: 16,
      fit: BoxFit.cover,
    );
  } else if (isAsia) {
    flagWidget = Image.asset(
      'assets/images/asia.jpg', // <- your custom Asia image
      width: 16,
      height: 16,
      fit: BoxFit.cover,
    );
  } else if (isValidCountryCode) {
    flagWidget = ClipOval(
      child: isValidCountryCode
          ? SvgPicture.network(
              'https://flagcdn.com/${validCountryCode}.svg',
              fit: BoxFit.cover,
              width: 44,
              height: 44,
              placeholderBuilder: (context) =>
                  Image.asset('assets/images/${sport}', fit: BoxFit.cover),
            )
          : Image.asset('assets/images/${sport}', fit: BoxFit.cover),
    );
  } else {
    flagWidget = Image.asset(
      'assets/images/${sport}', // <- your custom Euro image
      width: 16,
      height: 16,
      fit: BoxFit.cover,
    );
  }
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
              Image.asset(
                'assets/images/${sport}',
                fit: BoxFit.cover,
                width: 24,
              ),
              const SizedBox(height: 8),
              const Icon(
                Icons.alarm,
                size: 18,
                color: Color.fromARGB(255, 114, 124, 114),
              ),
              Text(
                formatDate(date),
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
              const SizedBox(height: 4),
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
                        child: flagWidget,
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
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              awayTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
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
                                        tipDescription,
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

Widget getMarketTips(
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

  //String tip = PredictionData.getPredictionValue(tipDescription);

  String homeTeam = teams[0].trim();
  String awayTeam = teams.length > 1 ? teams[1].replaceAll(".", "").trim() : '';

  String flagString = flag;

  List<String> parts = flagString.split(' - ');

  String countryName = parts[0].trim().toUpperCase();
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

  final bool isEuro = cleanSlugLower.contains('euro');
  final bool isAsia = cleanSlugLower.contains('asia');
  String rateString = data['rate'] ?? "0 - 0";

  // Split by " - " (space-dash-space)
  List<String> rates = rateString.split(' - ');

  // Parse to int safely, fallback to 0 if parsing fails
  double homeRate_int = double.tryParse(rates[0].trim()) ?? 0;
  double awayRate_int = (rates.length > 1)
      ? double.tryParse(rates[1].trim()) ?? 0
      : 0;

  // Determine the image widget to show
  Widget flagWidget;

  if (isEuro) {
    flagWidget = Image.asset(
      'assets/images/euro.jpg', // <- your custom Euro image
      width: 16,
      height: 16,
      fit: BoxFit.cover,
    );
  } else if (isAsia) {
    flagWidget = Image.asset(
      'assets/images/asia.jpg', // <- your custom Asia image
      width: 16,
      height: 16,
      fit: BoxFit.cover,
    );
  } else if (isValidCountryCode) {
    flagWidget = ClipOval(
      child: isValidCountryCode
          ? SvgPicture.network(
              'https://flagcdn.com/${validCountryCode}.svg',
              fit: BoxFit.cover,
              width: 44,
              height: 44,
              placeholderBuilder: (context) =>
                  Image.asset('assets/images/${sport}', fit: BoxFit.cover),
            )
          : Image.asset('assets/images/${sport}', fit: BoxFit.cover),
    );
  } else {
    flagWidget = Image.asset(
      'assets/images/${sport}', // <- your custom Euro image
      width: 16,
      height: 16,
      fit: BoxFit.cover,
    );
  }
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
              Image.asset(
                'assets/images/${sport}',
                fit: BoxFit.cover,
                width: 24,
              ),
              const SizedBox(height: 8),
              const Icon(
                Icons.alarm,
                size: 18,
                color: Color.fromARGB(255, 114, 124, 114),
              ),
              Text(
                formatDate(date),
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
              const SizedBox(height: 4),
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
                        child: flagWidget,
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
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              awayTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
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
                                        tipDescription,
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
                                  odd,
                                  style: const TextStyle(
                                    color: secondary,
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
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

double get70Percent(String odd) {
  final value = double.tryParse(odd?.toString() ?? '');
  return value != null ? (value * 0.7) : 0.0;
}

String formatDate(String rawDate) {
  try {
    final parsedDate = DateFormat("yyyy-MM-dd").parse(rawDate);
    final now = DateTime.now();

    // Otherwise format as: 5 Oct 2025
    return DateFormat("d MMM").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}
