import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/color/colors.dart';
import 'dart:convert';

import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/countdown_progress_button.dart';
import 'package:onewinner/screens/country_code.dart' as CountryData;
import 'package:onewinner/screens/market_prediction_dart.dart';
import 'package:onewinner/screens/sports/prediction_details.dart';
import 'package:onewinner/screens/sports/prediction_result_details.dart';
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

class _PredictionsScreenState extends State<PredictionsScreen>
    with WidgetsBindingObserver {
  Timer? _timer;

  bool _isLoading = true;
  bool isDeviceConnected = false;
  Map<String, List<Map<String, dynamic>>> tips = {};
  List resultTips = [];
  CancelableOperation? _fetchTipsOperation;
  CancelableOperation? _fetchTipsResultsOperation;

  final DateTime startDate = DateTime.now().subtract(Duration(days: 14));
  final DateTime endDate = DateTime.now();
  DateTime _selectedDate = DateTime.now();

  bool _isInterstitialAdLoaded = false;
  InterstitialAd? _interstitialAd;
  int pastDateClickCount = 0;

  List<dynamic>? fixtures;
  bool showLiveOnly = false;
  bool _expandAll = true;

  int _expandTrigger = 0; // 🔥 THIS IS KEY
  Map<String, bool> expandedState = {};

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndFetchTips();
    _loadInterstitialAd();

    WidgetsBinding.instance.addObserver(this);

    _loadData();

    // 🔥 AUTO REFRESH EVERY 5 MINUTES
    _timer = Timer.periodic(const Duration(minutes: 5), (_) {
      print("⏱ Auto refresh triggered");
      _loadData(forceRefresh: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print("🔄 App resumed → refreshing");

      _clearTodayCache();

      _loadData();
    }
  }

  @override
  void dispose() {
    _fetchTipsOperation?.cancel();
    _fetchTipsResultsOperation?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);

    final bool isToday = _isSameDay(_selectedDate, DateTime.now());
    final String cacheKey = isToday
        ? 'today'
        : _selectedDate.toIso8601String().split('T')[0];

    final box = Hive.box('fixturesBox');

    // 🔥 Only clear cache for TODAY when forceRefresh is true
    if (forceRefresh && isToday && box.containsKey('today')) {
      await box.delete('today');
      print('🗑 Today\'s cache cleared (force refresh)');
    }

    // Past dates are permanent → Do NOT clear them automatically
    // Only clear if user explicitly wants to (via separate button)

    try {
      if (isToday) {
        await fetchTips(); // Today's tips
      } else {
        await fetchTipResults(cacheKey); // Past date tips (cached permanently)
      }
    } catch (e) {
      print('❌ Error loading data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Clear ONLY today's cache (recommended for pull-to-refresh)
  Future<void> _clearTodayCache() async {
    final box = Hive.box('fixturesBox');
    if (box.containsKey('today')) {
      await box.delete('today');
      print('🗑 Today\'s fixtures cache cleared');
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

  Future<void> fetchTips() async {
    try {
      if (mounted) {
        setState(() => _isLoading = true);
      }

      List<dynamic> picks = await ApiService.fetchTodayFixtures(context);

      if (picks.isEmpty) {
        _showMessage('No picks yet!');
        setState(() => _isLoading = false);
        return;
      }

      // Group fixtures by league name
      final Map<String, List<Map<String, dynamic>>> grouped = {};

      for (var item in picks) {
        final String leagueName = item['league']?.toString() ?? 'Other Leagues';
        if (!grouped.containsKey(leagueName)) {
          grouped[leagueName] = [];
        }
        grouped[leagueName]!.add(Map<String, dynamic>.from(item));
      }

      if (mounted) {
        setState(() {
          tips = grouped; // Now tips is a Map<String, List>
          _isLoading = false;
        });
      }
    } catch (e) {
      _handleError(e, tips);
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> fetchTipResults(String mDate) async {
    print(mDate);
    try {
      setState(() {
        _isLoading = true;
      });

      List<dynamic> pickResults = await ApiService.fetchFixturesByDate(
        context,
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
      // _handleError(e, resultTips);
    }
  }

  void _handleError(dynamic e, Map<String, List<Map<String, dynamic>>> list) {
    _showMessage('Network error');
    if (mounted) {
      setState(() {
        list.clear();
        _isLoading = false;
      });
    }
  }

  Future<void> _checkConnectivityAndFetchTips() async {
    // Cancel any previous operation to avoid memory leaks
    _fetchTipsOperation?.cancel();

    try {
      final bool isConnected = await InternetConnectionChecker().hasConnection;

      if (isConnected) {
        _fetchTipsOperation = CancelableOperation.fromFuture(fetchTips());
      } else {
        _showMessage("No internet connection");
        // Optional: Load from cache even when offline
        await _loadFromCacheIfAvailable(isToday: true);
      }
    } catch (e) {
      _showMessage("Connection check failed");
      debugPrint('Connectivity error: $e');
    }
  }

  Future<void> _checkConnectivityAndFetchTipsResults(String mDate) async {
    // Cancel previous operation
    _fetchTipsResultsOperation?.cancel();

    try {
      final bool isConnected = await InternetConnectionChecker().hasConnection;

      if (isConnected) {
        _fetchTipsResultsOperation = CancelableOperation.fromFuture(
          fetchTipResults(mDate),
        );
      } else {
        _showMessage("No internet connection");
        // Optional: Try loading from cache for past dates
        await _loadFromCacheIfAvailable(isToday: false, date: mDate);
      }
    } catch (e) {
      _showMessage("Connection check failed");
      debugPrint('Connectivity error: $e');
    }
  }

  Future<void> _loadFromCacheIfAvailable({
    required bool isToday,
    String? date,
  }) async {
    final box = Hive.box('fixturesBox');
    final key = isToday ? 'today' : (date ?? '');

    if (box.containsKey(key)) {
      print('📥 Loading from cache while offline for $key');
      // You can trigger your cache loading logic here
      if (isToday) {
        await fetchTips(); // This will now load from cache if implemented
      } else if (date != null) {
        await fetchTipResults(date);
      }
    } else {
      _showMessage("No internet and no cached data available");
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
        _checkConnectivityAndFetchTips();
      } else {
        _checkConnectivityAndFetchTipsResults(formattedDate);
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

          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    showLiveOnly = !showLiveOnly;
                  });
                },

                label: Container(
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(8),
                  ),

                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: showLiveOnly ? secondary : primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          showLiveOnly ? "Live Matches" : "Show Live",
                          style: TextStyle(
                            color: const Color.fromARGB(255, 222, 220, 220),
                            fontSize: 12,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _expandAll = !_expandAll;

                              expandedState.updateAll(
                                (key, value) => _expandAll,
                              );
                            });
                          },
                          child: Text(
                            _expandAll ? "Collapse All" : "Expand All",
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              // New Linear Countdown Button
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: LinearCountdownButton(
                    text: "Predictions",
                    color: const Color.fromARGB(255, 236, 220, 5),
                    height: 32,
                    onPressed: () {
                      print("Button clicked!");
                      // Put your logic here (refresh, fetch, etc.)
                    },
                  ),
                ),
              ),
            ],
          ),

          Expanded(
            child: RefreshIndicator(
              color: secondary,
              onRefresh: () async {
                if (_isSameDay(_selectedDate, DateTime.now())) {
                  await _clearTodayCache();
                }
                await _loadData(forceRefresh: true);
              },
              child: _isLoading
                  ? const Center(
                      child: CupertinoActivityIndicator(
                        radius: 15,
                        color: secondary,
                      ),
                    )
                  : (tips.isEmpty && resultTips.isEmpty)
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 150),
                        Center(
                          child: Text(
                            "No tips available yet for the selected date.",
                            style: TextStyle(
                              color: Color.fromARGB(255, 192, 190, 190),
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    )
                  : _buildGroupedList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupedList() {
    final bool isToday = _isSameDay(_selectedDate, DateTime.now());

    if (!isToday) {
      // Past dates - keep simple flat list
      return ListView.builder(
        padding: const EdgeInsets.all(0),
        itemCount: resultTips.length,
        itemBuilder: (context, index) {
          return getMarketTipResults(context, resultTips[index]);
        },
      );
    }

    // Group today's tips by league
    final Map<String, List<Map<String, dynamic>>> grouped = {};

    for (var item in tips.values) {
      for (var match in item) {
        if (match is Map<String, dynamic>) {
          final String leagueName =
              match['league']?.toString() ?? 'Other Leagues';
          grouped.putIfAbsent(leagueName, () => []).add(match);
        }
      }
    }

    if (grouped.isEmpty) {
      return const Center(
        child: Text(
          "No tips available yet for today.",
          style: TextStyle(color: Colors.grey, fontSize: 16),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(0),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final String leagueName = grouped.keys.elementAt(index);
        final List<Map<String, dynamic>> matches = grouped[leagueName]!;

        final firstMatch = matches.first;

        final String leagueFlag = firstMatch['league_logo']?.toString() ?? '';

        final String leagueCountry =
            firstMatch['league_country']?.toString() ?? '';

        // 🔥 CREATE UNIQUE KEY
        final String groupKey = "${leagueCountry}_${leagueName}";

        // 🔥 ENSURE STATE EXISTS
        expandedState.putIfAbsent(groupKey, () => true);

        final statuses = matches
            .map((m) => (m['status'] ?? '').toString().toUpperCase())
            .toList();

        // 🔥 ANY LIVE
        final bool hasLiveMatch = statuses.any(
          (s) => ["1H", "2H", "LIVE", "ET"].contains(s),
        );

        // 🔥 ALL FINISHED
        final bool allFinished =
            statuses.isNotEmpty &&
            statuses.every((s) => ["FT", "AET", "PEN"].contains(s));

        return _LeagueGroup(
          key: ValueKey(groupKey),
          groupKey: groupKey,
          leagueName: leagueName,
          leagueFlag: leagueFlag,
          leagueCountry: leagueCountry,
          matches: matches,
          isExpanded: expandedState[groupKey]!,
          hasLiveMatch: hasLiveMatch,
          isFinished: allFinished, // 🔥 ADD THIS
          onToggle: (value) {
            setState(() {
              expandedState[groupKey] = value;
            });
          },
        );
      },
    );
  }
}

class _LeagueGroup extends StatefulWidget {
  final String leagueName;
  final String leagueFlag;
  final String leagueCountry;
  final List<Map<String, dynamic>> matches;

  final String groupKey;
  final bool isExpanded;
  final Function(bool) onToggle;
  final bool hasLiveMatch;
  final bool isFinished;

  const _LeagueGroup({
    super.key,
    required this.groupKey,
    required this.leagueName,
    required this.leagueFlag,
    required this.leagueCountry,
    required this.matches,
    required this.isExpanded,
    required this.onToggle,
    required this.hasLiveMatch,
    required this.isFinished,
  });

  @override
  State<_LeagueGroup> createState() => _LeagueGroupState();
}

class _LeagueGroupState extends State<_LeagueGroup> {
  @override
  Widget build(BuildContext context) {
    final isExpanded = widget.isExpanded; // ✅ correct place

    return Container(
      decoration: BoxDecoration(
        color: widget.hasLiveMatch
            ? offbutton // live bg
            : primary,

        border: Border(
          left: BorderSide(
            width: 3,
            color: widget.hasLiveMatch
                ? secondary // 🔥 LIVE
                : widget.isFinished
                ? const Color.fromARGB(255, 209, 142, 9) // 🔥 ALL FT
                : Colors.transparent,
          ),
          bottom: BorderSide(color: primary, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          InkWell(
            onTap: () {
              widget.onToggle(!isExpanded); // ✅ toggle via parent
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  if (widget.leagueFlag.isNotEmpty)
                    Image.network(
                      widget.leagueFlag,
                      width: 24,
                      height: 24,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.shield,
                          size: 16,
                          color: Colors.grey,
                        );
                      },
                    ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.leagueCountry.isNotEmpty &&
                            widget.leagueCountry.toLowerCase() != 'world')
                          Text(
                            widget.leagueCountry,
                            style: TextStyle(
                              color: white_100.withOpacity(0.75),
                              fontSize: 12,
                            ),
                          ),
                        Text(
                          widget.leagueName,
                          style: const TextStyle(
                            color: Color.fromARGB(255, 250, 245, 245),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: white_100.withOpacity(0.8),
                  ),
                ],
              ),
            ),
          ),

          // Content
          if (isExpanded)
            Column(
              children: [
                ...widget.matches.map((match) => getMarketTips(context, match)),
                const SizedBox(height: 12),
              ],
            ),
        ],
      ),
    );
  }
}

Widget getMarketTips(BuildContext context, Map<String, dynamic> data) {
  final String statusShort = (data['status'] ?? 'NS').toString().toUpperCase();

  final bool isNotStarted = statusShort == 'NS';

  final int? elapsed = int.tryParse(data['elapsed']?.toString() ?? '');
  final int? extra = int.tryParse(data['extra']?.toString() ?? '');

  String liveTimeDisplay = '';

  // 🔥 CLEAN DISPLAY LOGIC
  if (statusShort == 'HT' || statusShort == 'FT') {
    liveTimeDisplay = statusShort;
  } else if (!isNotStarted && elapsed != null) {
    if (extra != null && extra > 0) {
      liveTimeDisplay = "$elapsed+$extra'";
    } else {
      liveTimeDisplay = "$elapsed'";
    }
  }

  // Match time for Not Started
  String matchTime = "--:--";
  if (data['match_datetime'] != null) {
    try {
      DateTime utcTime = DateTime.parse(data['match_datetime']);
      DateTime localTime = utcTime.toLocal();
      matchTime =
          "${localTime.hour.toString().padLeft(2, '0')}:${localTime.minute.toString().padLeft(2, '0')}";
    } catch (_) {}
  }

  final int? homeScore = int.tryParse(data['home_score']?.toString() ?? '');
  final int? awayScore = int.tryParse(data['away_score']?.toString() ?? '');

  final String homeTeam = data['home_team'] ?? '';
  final String awayTeam = data['away_team'] ?? '';
  final String homeLogo = data['home_logo'] ?? '';
  final String awayLogo = data['away_logo'] ?? '';

  return InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PredictionDetails(
            initialData: data,
            fixtureId: data['fixture_id'] as int,
          ),
        ),
      );
    },
    child: Card(
      color: const Color.fromARGB(179, 11, 37, 56),
      elevation: 0,
      clipBehavior: Clip.hardEdge,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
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

            /// CENTER COLUMN: Time / Score + Status + Elapsed
            Column(
              children: [
                // Top: Score (if match started) or Time
                if (!isNotStarted && homeScore != null && awayScore != null)
                  Text(
                    "$homeScore - $awayScore",
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: white_100,
                    ),
                  )
                else
                  Text(
                    matchTime,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: white,
                    ),
                  ),

                const SizedBox(height: 8),

                // Bottom: Status + Elapsed Time
                if (!isNotStarted)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Status (e.g. 1H, 2H, HT, FT)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: offbutton,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          children: [
                            Text(
                              statusShort,
                              style: TextStyle(
                                color:
                                    statusShort == 'FT' || statusShort == 'AET'
                                    ? Colors.greenAccent
                                    : secondary,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            // Elapsed Time (beside status) → 1H:43'
                            if (liveTimeDisplay.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Text(
                                  liveTimeDisplay,
                                  style: const TextStyle(
                                    color: Colors.orangeAccent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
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

Widget getMarketTipResults(BuildContext context, Map<String, dynamic> data) {
  var odd = data['odd'] ?? '';
  var time = data['match_time'].toString().replaceAll('GMT', '').trim();

  String homeTeam = data['home_team'] ?? '';
  String awayTeam = data['away_team'] ?? '';

  String homeLogo = data['home_logo'] ?? '';
  String awayLogo = data['away_logo'] ?? '';
  String status = data['status'] ?? '';

  int? homeScore = int.tryParse(data['home_score']?.toString() ?? '');
  int? awayScore = int.tryParse(data['away_score']?.toString() ?? '');

  String tip = (data['prediction'] ?? '').toString().toUpperCase();

  bool? isWin;

  // Only calculate when match finished
  if (status == 'FT' && homeScore != null && awayScore != null) {
    if (tip == 'HOME DC') {
      isWin = homeScore >= awayScore;
    } else if (tip == 'AWAY DC') {
      isWin = awayScore >= homeScore;
    }
  }
  Widget resultIcon;

  if (status != 'FT') {
    resultIcon = const Icon(Icons.access_time, size: 18, color: Colors.grey);
  } else if (isWin == true) {
    resultIcon = const Icon(
      Icons.check_circle,
      size: 20,
      color: Colors.greenAccent,
    );
  } else if (isWin == false) {
    resultIcon = const Icon(Icons.cancel, size: 20, color: Colors.redAccent);
  } else {
    resultIcon = const Icon(Icons.remove, size: 20, color: Colors.grey);
  }

  return InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PredictionResultDetails(
            initialData: data,
            fixtureId: data['fixture_id'] as int,
          ),
        ),
      );
    },
    child: Card(
      color: const Color.fromARGB(179, 11, 37, 56),
      elevation: 0,
      clipBehavior: Clip.hardEdge,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Column with Calendar Icon and Time
            Column(
              children: [
                Text(
                  tip,
                  style: const TextStyle(
                    color: Color.fromARGB(255, 251, 240, 240),
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 4),

                Text(
                  odd,
                  style: const TextStyle(
                    fontFamily: 'CustomFontMedium',
                    color: secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                resultIcon,
              ],
            ),

            // Vertical Divider
            Container(
              width: .5,
              height: 60,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: const Color.fromARGB(255, 83, 83, 83),
            ),

            // Match Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Teams + Logos
                  Row(
                    children: [
                      // Home Team
                      _teamLogo(homeLogo),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          homeTeam,
                          style: const TextStyle(
                            fontFamily: 'CustomFontMedium',
                            fontSize: 14,
                            color: white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      // Away Team
                      _teamLogo(awayLogo),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          awayTeam,
                          style: const TextStyle(
                            fontFamily: 'CustomFontMedium',
                            fontSize: 14,
                            color: white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Odd + Arrow
            Column(
              children: [
                Text(
                  status,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color.fromARGB(255, 157, 153, 153),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            // Odd + Arrow
            Column(
              children: [
                Text(
                  homeScore?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: white_100,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  awayScore?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: white_100,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ],
        ),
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
    width: 24,
    height: 24,
    fit: BoxFit.contain,
    errorBuilder: (context, error, stackTrace) {
      return const Icon(Icons.shield, size: 16, color: Colors.grey);
    },
  );
}
