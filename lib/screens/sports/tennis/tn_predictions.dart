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
import 'package:onewinner/screens/sports/basketball/bb_predictions.dart';

class TnPredictions extends StatefulWidget {
  const TnPredictions({super.key});

  @override
  State<TnPredictions> createState() => _MarketTipsState();
}

class _MarketTipsState extends State<TnPredictions> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List tips = [];
  List resultTips = [];
  CancelableOperation? _fetchTennisOperation;
  CancelableOperation? _fetchTennisResultsOperation;

  final DateTime startDate = DateTime.now().subtract(Duration(days: 14));
  final DateTime endDate = DateTime.now();
  DateTime _selectedDate = DateTime.now();
  bool _isInterstitialAdLoaded = false;
  InterstitialAd? _interstitialAd;
  int pastDateClickCount = 0;

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndfetchTennis();
    _loadInterstitialAd();
  }

  @override
  void dispose() {
    _fetchTennisOperation?.cancel();
    _fetchTennisResultsOperation?.cancel();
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

  Future<void> fetchTennis() async {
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

      if (mounted) {
        setState(() {
          tips = picks;
          _isLoading = false;
        });
      }
      print(tips);
    } catch (e) {
      _handleError(e, tips);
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
      _fetchTennisOperation = CancelableOperation.fromFuture(fetchTennis());
    } else {
      _showMessage("No internet connection");
    }
  }

  Future<void> fetchTennisResults(String mDate) async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }
      print(mDate);

      List<dynamic> picks = await ApiService.fetchTennisResults(context, mDate);

      if (picks.isEmpty) _showMessage('No picks yet!');
      picks = picks.reversed.toList();

      if (mounted) {
        setState(() {
          resultTips = picks;
          _isLoading = false;
        });
      }
      print(picks);
    } catch (e) {
      _handleError(e, tips);
    }
  }

  Future<void> _checkConnectivityAndfetchTennisResults(String mDate) async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchTennisResultsOperation = CancelableOperation.fromFuture(
        fetchTennisResults(mDate),
      );
    } else {
      _showMessage("No internet connection");
    }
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
        _checkConnectivityAndfetchTennis();
      } else {
        _checkConnectivityAndfetchTennisResults(formattedDate);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const int adFrequency = 10; // Show ad every 10 items

    return Scaffold(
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
                        ? tips.length + (tips.length ~/ adFrequency)
                        : resultTips.length +
                              (resultTips.length ~/ adFrequency),

                    itemBuilder: (context, index) {
                      // Insert ad every `adFrequency` items
                      if (index != 0 && index % adFrequency == 0) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: SizedBox(
                            height: 100, // Placeholder for ad
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: Colors.grey),
                              child: Center(
                                child: Text("Native Ad Placeholder"),
                              ),
                            ),
                          ),
                        );
                      }

                      // Adjust index for real data
                      final int actualIndex = index - (index ~/ adFrequency);

                      return _isSameDay(_selectedDate, DateTime.now())
                          ? getPredictionTips(
                              context,
                              tips[actualIndex],
                              'tennis.png',
                            )
                          : getPredictionTipResults(
                              context,
                              resultTips[actualIndex],
                              'tennis.png',
                            );
                    },
                  ),
          ),
        ],
      ),
    );
  }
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
