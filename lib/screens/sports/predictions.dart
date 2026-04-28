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

import 'package:onewinner/screens/country_code.dart' as CountryData;
import 'package:onewinner/screens/market_prediction_dart.dart';
import 'package:onewinner/screens/sports/prediction_details.dart';
import 'package:onewinner/screens/subscribe.dart';
import 'package:onewinner/services/tracking_serving.dart';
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

  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  int _expandTrigger = 0; // 🔥 THIS IS KEY
  Map<String, bool> expandedState = {};
  String _expandCollapseImage = 'assets/images/expand.png';

  int getPriority(List<Map<String, dynamic>> matches) {
    final statuses = matches.map(
      (m) => (m['status'] ?? '').toString().toUpperCase(),
    );

    if (statuses.any((s) => ["1H", "2H", "LIVE", "ET"].contains(s))) {
      return 0; // 🔴 LIVE
    }

    if (statuses.every((s) => ["FT", "AET", "PEN"].contains(s))) {
      return 2; // ⚪ FINISHED
    }

    return 1; // 🟡 UPCOMING
  }

  // Update your build method where the filter button should be added:
  @override
  void initState() {
    super.initState();
    // Listen to subscription changes
    SubscriptionManager.subscriptionStatus.addListener(_onSubscriptionChanged);

    _checkConnectivityAndFetchTips();
    _loadInterstitialAd();

    WidgetsBinding.instance.addObserver(this);

    // 🔥 AUTO REFRESH EVERY 5 MINUTES (only for today)
    _timer = Timer.periodic(const Duration(minutes: 5), (_) {
      print("⏱ Auto refresh triggered");
      _loadData(forceRefresh: true);
    });
  }

  void _onSubscriptionChanged() {
    // Update UI when subscription status changes
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print("🔄 App resumed → refreshing");

      // Only clear and refresh today's data when app comes back to foreground
      if (_isSameDay(_selectedDate, DateTime.now())) {
        _clearTodayCache();
        _loadData(forceRefresh: true);
      } else {
        // For past dates, just reload from cache (no force refresh)
        _loadData(forceRefresh: false);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAdaptiveBanner();
  }

  Future<void> _loadAdaptiveBanner() async {
    final AnchoredAdaptiveBannerAdSize? adaptiveBannerSize =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
          MediaQuery.of(context).size.width.toInt(),
        );

    if (adaptiveBannerSize != null) {
      _bannerAd = BannerAd(
        adUnitId: adsUnits.BannerAd,
        size: adaptiveBannerSize,
        request: AdRequest(
          nonPersonalizedAds: !TrackingService.isPersonalizedAds,
        ),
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
    }
  }

  @override
  void dispose() {
    _fetchTipsOperation?.cancel();
    _fetchTipsResultsOperation?.cancel();
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    SubscriptionManager.subscriptionStatus.removeListener(
      _onSubscriptionChanged,
    );
    super.dispose();
  }

  // ────────────────────────────────────────────────
  // Main data loading method
  // ────────────────────────────────────────────────
  Future<void> _loadData({bool forceRefresh = false}) async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    final bool isToday = _isSameDay(_selectedDate, DateTime.now());
    final String cacheKey = isToday
        ? 'today'
        : _selectedDate.toIso8601String().split('T')[0];

    final box = Hive.box('fixturesBox');

    // Only clear cache for TODAY when forceRefresh is requested
    if (forceRefresh && isToday && box.containsKey('today')) {
      await box.delete('today');
      print('🗑 Today\'s cache cleared (force refresh)');
    }

    try {
      if (isToday) {
        await fetchTips(
          forceRefresh: forceRefresh,
        ); // Today's tips (can use cache-first logic)
      } else {
        await fetchTipResults(cacheKey); // Past dates = permanent cache
      }
    } catch (e) {
      print('❌ Error loading data: $e');
      // Optional: show user-friendly message
      // _showMessage("Failed to load data. Please check your connection.");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Optional: Keep the old one if you still need it sometimes
  Future<void> _clearTodayCache() async {
    final box = Hive.box('fixturesBox');
    if (box.containsKey('today')) {
      await box.delete('today');
      print('🗑 Today\'s fixtures cache cleared');
    }
  }

  Icon _getFilterIcon() {
    switch (_selectedFilter) {
      case FilterType.live:
        return const Icon(
          Icons.fiber_manual_record,
          size: 14,
          color: Colors.redAccent,
        );
      case FilterType.upcoming:
        return const Icon(Icons.schedule, size: 14, color: Colors.blue);
      case FilterType.finished:
        return const Icon(Icons.check_circle, size: 14, color: Colors.green);
      default:
        return const Icon(Icons.filter_list, size: 14, color: Colors.white70);
    }
  }

  String _getFilterText() {
    switch (_selectedFilter) {
      case FilterType.live:
        return 'Live';
      case FilterType.upcoming:
        return 'Upcoming';
      case FilterType.finished:
        return 'Finished';
      default:
        return 'All';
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

  Future<void> fetchTips({bool forceRefresh = false}) async {
    try {
      if (mounted) {
        setState(() => _isLoading = true);
      }

      List<dynamic> picks = await ApiService.fetchTodayFixtures(
        context,
        forceRefresh: forceRefresh,
      );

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
        print(resultTips);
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
        _fetchTipsOperation = CancelableOperation.fromFuture(
          _loadData(forceRefresh: false),
        );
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
        actions: [],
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
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Filter Dropdown Button
                Container(
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: PopupMenuButton<FilterType>(
                    offset: const Offset(0, 40),
                    onSelected: (FilterType value) {
                      setState(() {
                        _selectedFilter = value;
                      });
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: FilterType.all,
                        child: Row(
                          children: [
                            Icon(Icons.list, size: 18),
                            SizedBox(width: 8),
                            Text('All Matches'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: FilterType.live,
                        child: Row(
                          children: [
                            Icon(
                              Icons.fiber_manual_record,
                              size: 18,
                              color: Colors.redAccent,
                            ),
                            SizedBox(width: 8),
                            Text('Live Matches'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: FilterType.upcoming,
                        child: Row(
                          children: [
                            Icon(Icons.schedule, size: 18, color: Colors.blue),
                            SizedBox(width: 8),
                            Text('Upcoming Matches'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: FilterType.finished,
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 18,
                              color: Colors.green,
                            ),
                            SizedBox(width: 8),
                            Text('Finished Matches'),
                          ],
                        ),
                      ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          _getFilterIcon(),
                          const SizedBox(width: 6),
                          Text(
                            _getFilterText(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_drop_down,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                // Expand/Collapse Button
                Container(
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _expandAll = !_expandAll;
                        expandedState.updateAll((key, value) => _expandAll);
                        _expandCollapseImage = _expandAll
                            ? 'assets/images/collapse.png'
                            : 'assets/images/expand.png';
                      });
                    },
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        _expandAll ? white_100 : white_100,
                        BlendMode.srcIn,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Image.asset(
                          _expandCollapseImage,
                          height: 18,
                          width: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              color: secondary,
              onRefresh: () async {
                final bool isToday = _isSameDay(_selectedDate, DateTime.now());
                final String cacheKey = isToday
                    ? 'today'
                    : _selectedDate.toIso8601String().split('T')[0];

                final box = Hive.box('fixturesBox');

                if (box.containsKey(cacheKey)) {
                  await box.delete(cacheKey);
                  print('🗑 Cleared cache for: $cacheKey');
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

      bottomNavigationBar: SubscriptionManager.subscriptionStatus.value
          ? null
          : (_isBannerAdLoaded && _bannerAd != null
                ? Container(
                    height: _bannerAd!.size.height.toDouble(),
                    child: AdWidget(ad: _bannerAd!),
                  )
                : null),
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

          // Apply filter before adding to grouped
          bool shouldInclude = true;
          final String status = (match['status'] ?? '')
              .toString()
              .toUpperCase();

          switch (_selectedFilter) {
            case FilterType.live:
              shouldInclude = ["1H", "2H", "LIVE", "HT", "ET"].contains(status);
              break;
            case FilterType.upcoming:
              shouldInclude = ![
                "FT",
                "AET",
                "PEN",
                "1H",
                "2H",
                "LIVE",
                "HT",
                "ET",
              ].contains(status);
              break;
            case FilterType.finished:
              shouldInclude = ["FT", "AET", "PEN"].contains(status);
              break;
            default:
              shouldInclude = true;
          }

          if (shouldInclude) {
            grouped.putIfAbsent(leagueName, () => []).add(match);
          }
        }
      }
    }

    if (grouped.isEmpty) {
      return const Center(
        child: Text(
          "No tips available for the selected filter.",
          style: TextStyle(color: Colors.grey, fontSize: 16),
        ),
      );
    }

    // Use the filtered sorting
    final sortedKeys = _getSortedKeys(grouped);

    return ListView.builder(
      padding: const EdgeInsets.all(0),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final String leagueName = sortedKeys[index];
        final List<Map<String, dynamic>> matches = grouped[leagueName]!;

        final firstMatch = matches.first;
        final String leagueFlag = firstMatch['league_logo']?.toString() ?? '';
        final String leagueCountry =
            firstMatch['league_country']?.toString() ?? '';

        final String groupKey = "${leagueCountry}_${leagueName}";
        expandedState.putIfAbsent(groupKey, () => true);

        final statuses = matches
            .map((m) => (m['status'] ?? '').toString().toUpperCase())
            .toList();

        final bool hasLiveMatch = statuses.any(
          (s) => ["1H", "2H", "LIVE", "ET"].contains(s),
        );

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
          isFinished: allFinished,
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
    final isExpanded = widget.isExpanded;

    // Determine group status
    bool hasLive = widget.hasLiveMatch;
    bool allFinished = widget.isFinished;
    bool hasUpcoming = !hasLive && !allFinished && widget.matches.isNotEmpty;

    // Status color and badge
    Color statusColor;
    String statusText;
    IconData statusIcon;

    if (hasLive) {
      statusColor = Colors.redAccent;
      statusText = 'LIVE';
      statusIcon = Icons.fiber_manual_record;
    } else if (allFinished) {
      statusColor = Colors.green;
      statusText = 'FINISHED';
      statusIcon = Icons.check_circle;
    } else if (hasUpcoming) {
      statusColor = const Color.fromARGB(255, 236, 220, 5);
      statusText = 'UPCOMING';
      statusIcon = Icons.schedule;
    } else {
      statusColor = Colors.grey;
      statusText = '';
      statusIcon = Icons.info;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, primary],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
          width: hasLive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          InkWell(
            onTap: () {
              widget.onToggle(!isExpanded);
            },
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),

            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                color: Colors.transparent,
              ),
              child: Row(
                children: [
                  // League Flag with gradient circle background
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.1),
                          Colors.white.withOpacity(0.05),
                        ],
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(color: offbutton, width: 1),
                    ),
                    child: Center(
                      child: widget.leagueFlag.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Image.network(
                                widget.leagueFlag,
                                width: 28,
                                height: 28,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  return Icon(
                                    Icons.sports_soccer,
                                    size: 20,
                                    color: Colors.grey,
                                  );
                                },
                              ),
                            )
                          : Icon(
                              Icons.sports_soccer,
                              size: 20,
                              color: Colors.grey,
                            ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // League Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // League Name
                            Expanded(
                              child: Text(
                                widget.leagueName,
                                style: const TextStyle(
                                  color: white_100,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),

                            // Status Badge
                            if (statusText.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: statusColor.withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (hasLive)
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: const BoxDecoration(
                                          color: Colors.redAccent,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    else
                                      Icon(
                                        statusIcon,
                                        size: 10,
                                        color: statusColor,
                                      ),
                                    const SizedBox(width: 4),
                                    Text(
                                      statusText,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 4),

                        // League Country
                        if (widget.leagueCountry.isNotEmpty &&
                            widget.leagueCountry.toLowerCase() != 'world')
                          Row(
                            children: [
                              Text(
                                widget.leagueCountry,
                                style: TextStyle(
                                  color: white_100.withOpacity(0.6),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),

                        // Match count indicator
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${widget.matches.length} ${widget.matches.length == 1 ? 'match' : 'matches'}',
                            style: TextStyle(
                              color: white_100.withOpacity(0.4),
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Expand/Collapse Icon with animation
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        color: white_100.withOpacity(0.7),
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Animated Content
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 300),
            crossFadeState: isExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Column(
              children: [
                const Divider(color: Colors.white24, height: 1, thickness: 0.5),
                const SizedBox(height: 8),
                ...widget.matches.asMap().entries.map((entry) {
                  final index = entry.key;
                  final match = entry.value;

                  return Column(
                    children: [
                      getMarketTips(context, match),
                      if (index < widget.matches.length - 1)
                        const SizedBox(height: 4),
                    ],
                  );
                }),
                const SizedBox(height: 12),
              ],
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

Widget getMarketTips(BuildContext context, Map<String, dynamic> data) {
  final String statusShort = (data['status'] ?? 'NS').toString().toUpperCase();

  final bool isNotStarted = statusShort == 'NS';
  final bool isFinished =
      statusShort == 'FT' || statusShort == 'AET' || statusShort == 'PEN';
  final bool isLive = !isNotStarted && !isFinished;

  final int? elapsed = int.tryParse(data['elapsed']?.toString() ?? '');
  final int? extra = int.tryParse(data['extra']?.toString() ?? '');

  String liveTimeDisplay = '';

  // Clean display logic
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

  // Determine score color based on result (if finished)
  Color homeScoreColor = white_100;
  Color awayScoreColor = white_100;

  if (isFinished && homeScore != null && awayScore != null) {
    if (homeScore > awayScore) {
      homeScoreColor = Colors.greenAccent;
      awayScoreColor = white_100.withOpacity(0.6);
    } else if (awayScore > homeScore) {
      awayScoreColor = Colors.greenAccent;
      homeScoreColor = white_100.withOpacity(0.6);
    }
  }

  // Status color and icon (only for non-NS matches)
  Color statusColor;
  IconData statusIcon;
  String statusText;

  if (isFinished) {
    statusColor = Colors.green;
    statusIcon = Icons.check_circle;
    statusText = 'FT';
  } else if (isLive) {
    statusColor = Colors.redAccent;
    statusIcon = Icons.fiber_manual_record;
    statusText = 'LIVE';
  } else {
    // For NS matches, we won't show this anyway
    statusColor = const Color.fromARGB(255, 152, 243, 33);
    statusIcon = Icons.schedule;
    statusText = 'UPCOMING';
  }

  return TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 400),
    builder: (context, double value, child) {
      return Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: child,
        ),
      );
    },
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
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
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [primary, offbutton],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            // Live pulse animation (only for live matches)
            if (isLive)
              Positioned(
                top: 8,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'LIVE',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Main content
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              child: Row(
                children: [
                  // HOME TEAM
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _teamLogoStyled(homeLogo, size: 48),
                        const SizedBox(height: 10),
                        Text(
                          homeTeam,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                          style: TextStyle(
                            color: white_100,
                            fontSize: 13,
                            fontWeight: homeScoreColor == Colors.greenAccent
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // CENTER SECTION: Score/Time + Status
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Score (if started) or Time
                      if (!isNotStarted &&
                          homeScore != null &&
                          awayScore != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "$homeScore",
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: homeScoreColor,
                              ),
                            ),
                            Text(
                              " - ",
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: white_100.withOpacity(0.5),
                              ),
                            ),
                            Text(
                              "$awayScore",
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: awayScoreColor,
                              ),
                            ),
                          ],
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            matchTime,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: const Color.fromARGB(255, 244, 244, 244),
                            ),
                          ),
                        ),

                      // ✅ Only show status badge if NOT NS (Not Started)
                      if (!isNotStarted) ...[
                        const SizedBox(height: 12),

                        // Status Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: statusColor.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isLive)
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Colors.redAccent,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              else
                                Icon(statusIcon, size: 10, color: statusColor),
                              const SizedBox(width: 6),
                              Text(
                                isFinished
                                    ? 'FT'
                                    : (isLive ? statusShort : statusShort),
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (liveTimeDisplay.isNotEmpty && !isFinished)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    "• $liveTimeDisplay",
                                    style: TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),

                  // AWAY TEAM
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _teamLogoStyled(awayLogo, size: 48),
                        const SizedBox(height: 10),
                        Text(
                          awayTeam,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                          style: TextStyle(
                            color: white_100,
                            fontSize: 13,
                            fontWeight: awayScoreColor == Colors.greenAccent
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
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

// Styled team logo widget
Widget _teamLogoStyled(String logoUrl, {double size = 48}) {
  if (logoUrl.isEmpty) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.1),
            Colors.white.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(size / 2),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Icon(Icons.sports_soccer, size: size - 16, color: Colors.grey),
    );
  }

  return Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white.withOpacity(0.1), Colors.white.withOpacity(0.05)],
      ),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size / 2),
      child: Image.network(
        logoUrl,
        width: size - 8,
        height: size - 8,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(size / 2),
            ),
            child: Icon(
              Icons.sports_soccer,
              size: size - 16,
              color: Colors.grey,
            ),
          );
        },
      ),
    ),
  );
}

// Original _teamLogo function (keep for backward compatibility)
Widget _teamLogo(String logoUrl) {
  return _teamLogoStyled(logoUrl, size: 48);
}

Widget getMarketTipResults(BuildContext context, Map<String, dynamic> data) {
  var odd = data['odd'] ?? '';
  var time = data['match_time'].toString().replaceAll('GMT', '').trim();

  String homeTeam = data['home_team'] ?? '';
  String awayTeam = data['away_team'] ?? '';
  String homeLogo = data['home_logo'] ?? '';
  String awayLogo = data['away_logo'] ?? '';
  String status = data['status'] ?? '';
  String tip = (data['prediction'] ?? '').toString().toUpperCase();

  int? homeScore = int.tryParse(data['home_score']?.toString() ?? '');
  int? awayScore = int.tryParse(data['away_score']?.toString() ?? '');

  bool? isWin;

  // Only calculate when match finished
  if (status == 'FT' && homeScore != null && awayScore != null) {
    if (tip == 'HOME DC') {
      isWin = homeScore >= awayScore;
    } else if (tip == 'AWAY DC') {
      isWin = awayScore >= homeScore;
    }
  }

  // Status badge color and text
  Color statusColor;
  String statusText;
  IconData statusIcon;

  switch (status) {
    case 'FT':
      statusColor = Colors.green;
      statusText = 'FINISHED';
      statusIcon = Icons.sports_soccer;
      break;
    case '1H':
    case '2H':
    case 'HT':
      statusColor = Colors.orange;
      statusText = 'LIVE';
      statusIcon = Icons.fiber_manual_record;
      break;
    case 'NS':
      statusColor = Colors.blue;
      statusText = 'UPCOMING';
      statusIcon = Icons.schedule;
      break;
    default:
      statusColor = Colors.grey;
      statusText = status;
      statusIcon = Icons.info;
  }

  return TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 400),
    builder: (context, double value, child) {
      return Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: child,
        ),
      );
    },
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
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
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [primary, primary],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Status badge in top-right corner
            Positioned(
              top: 8,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: statusColor.withOpacity(0.5),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 10, color: statusColor),
                    const SizedBox(width: 4),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // LEFT SECTION: Tip & Odd
                  Container(
                    width: 70,
                    child: Column(
                      children: [
                        // Odd value
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(width: 4),
                            Text(
                              odd,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        // Result icon
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: status == 'FT'
                                ? (isWin == true
                                      ? Colors.green.withOpacity(0.15)
                                      : isWin == false
                                      ? Colors.red.withOpacity(0.15)
                                      : Colors.grey.withOpacity(0.1))
                                : Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: status != 'FT'
                              ? const Icon(
                                  Icons.access_time,
                                  size: 18,
                                  color: Colors.grey,
                                )
                              : isWin == true
                              ? const Icon(
                                  Icons.check_circle,
                                  size: 20,
                                  color: secondary,
                                )
                              : isWin == false
                              ? const Icon(
                                  Icons.cancel,
                                  size: 20,
                                  color: Colors.redAccent,
                                )
                              : const Icon(
                                  Icons.remove,
                                  size: 20,
                                  color: Colors.grey,
                                ),
                        ),
                      ],
                    ),
                  ),

                  // Vertical Divider
                  Container(
                    width: 1,
                    height: 80,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.white.withOpacity(0.2),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),

                  // MIDDLE SECTION: Teams
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Home Team
                        Row(
                          children: [
                            _teamLogoStyled(homeLogo, size: 24),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                homeTeam,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: white_100,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        // Away Team
                        Row(
                          children: [
                            _teamLogoStyled(awayLogo, size: 24),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                awayTeam,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: white_100,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // RIGHT SECTION: Scores
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.05),
                          Colors.white.withOpacity(0.02),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          homeScore?.toString() ?? '-',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color:
                                status == 'FT' &&
                                    homeScore != null &&
                                    awayScore != null
                                ? (homeScore! > awayScore!
                                      ? secondary
                                      : white_100)
                                : white_100,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 20,
                          height: 1,
                          color: Colors.white.withOpacity(0.2),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          awayScore?.toString() ?? '-',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color:
                                status == 'FT' &&
                                    homeScore != null &&
                                    awayScore != null
                                ? (awayScore! > homeScore!
                                      ? Colors.greenAccent
                                      : white_100)
                                : white_100,
                          ),
                        ),
                      ],
                    ),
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

// Widget _teamLogo(String logoUrl) {
//   if (logoUrl.isEmpty) {
//     return const SizedBox(width: 18, height: 18);
//   }

//   return Image.network(
//     logoUrl,
//     width: 24,
//     height: 24,
//     fit: BoxFit.contain,
//     errorBuilder: (context, error, stackTrace) {
//       return const Icon(Icons.shield, size: 16, color: Colors.grey);
//     },
//   );
// }

// Add this enum at the top of your file or inside the class
enum FilterType { live, upcoming, finished, all }

// Add these variables in your _PredictionsScreenState class
FilterType _selectedFilter = FilterType.all;
bool _showFilterPopup = false;

// Add this method to sort leagues based on filter
List<String> _getSortedKeys(Map<String, List<Map<String, dynamic>>> grouped) {
  final sortedKeys = grouped.keys.toList();

  switch (_selectedFilter) {
    case FilterType.live:
      sortedKeys.sort((a, b) {
        final aHasLive = grouped[a]!.any(
          (m) => [
            "1H",
            "2H",
            "LIVE",
            "HT",
            "ET",
          ].contains(m['status']?.toString().toUpperCase()),
        );
        final bHasLive = grouped[b]!.any(
          (m) => [
            "1H",
            "2H",
            "LIVE",
            "HT",
            "ET",
          ].contains(m['status']?.toString().toUpperCase()),
        );
        if (aHasLive && !bHasLive) return -1;
        if (!aHasLive && bHasLive) return 1;
        return 0;
      });
      break;
    case FilterType.upcoming:
      sortedKeys.sort((a, b) {
        final aIsUpcoming = grouped[a]!.every(
          (m) => ![
            "FT",
            "AET",
            "PEN",
            "1H",
            "2H",
            "LIVE",
            "HT",
            "ET",
          ].contains(m['status']?.toString().toUpperCase()),
        );
        final bIsUpcoming = grouped[b]!.every(
          (m) => ![
            "FT",
            "AET",
            "PEN",
            "1H",
            "2H",
            "LIVE",
            "HT",
            "ET",
          ].contains(m['status']?.toString().toUpperCase()),
        );
        if (aIsUpcoming && !bIsUpcoming) return -1;
        if (!aIsUpcoming && bIsUpcoming) return 1;
        return 0;
      });
      break;
    case FilterType.finished:
      sortedKeys.sort((a, b) {
        final aIsFinished = grouped[a]!.every(
          (m) => [
            "FT",
            "AET",
            "PEN",
          ].contains(m['status']?.toString().toUpperCase()),
        );
        final bIsFinished = grouped[b]!.every(
          (m) => [
            "FT",
            "AET",
            "PEN",
          ].contains(m['status']?.toString().toUpperCase()),
        );
        if (aIsFinished && !bIsFinished) return -1;
        if (!aIsFinished && bIsFinished) return 1;
        return 0;
      });
      break;
    default:
      // All - use existing priority sorting
      sortedKeys.sort((a, b) {
        return getPriority(grouped[a]!).compareTo(getPriority(grouped[b]!));
      });
  }

  return sortedKeys;
}

int getPriority(List<Map<String, dynamic>> matches) {
  final statuses = matches.map(
    (m) => (m['status'] ?? '').toString().toUpperCase(),
  );

  if (statuses.any((s) => ["1H", "2H", "LIVE", "ET"].contains(s))) {
    return 0; // 🔴 LIVE
  }

  if (statuses.every((s) => ["FT", "AET", "PEN"].contains(s))) {
    return 2; // ⚪ FINISHED
  }

  return 1; // 🟡 UPCOMING
}
