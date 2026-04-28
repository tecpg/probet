import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/api/apiConfig.dart';
import 'dart:convert';

import 'package:onewinner/color/colors.dart';
import 'package:onewinner/rewardedAdManager.dart';
import 'package:onewinner/services/tracking_serving.dart';
import 'package:onewinner/subscription_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PredictionDetails extends StatefulWidget {
  final Map<String, dynamic> initialData;
  final int fixtureId;

  const PredictionDetails({
    super.key,
    required this.initialData,
    required this.fixtureId,
  });

  @override
  State<PredictionDetails> createState() => _PredictionDetailsState();
}

class _PredictionDetailsState extends State<PredictionDetails>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _details;
  bool _isLoadingDetails = true;
  String? _error;
  bool _isLoading = false;
  late TabController _tabController;
  List<dynamic> _filterBets(List bets, List<int> ids) {
    return bets.where((b) => ids.contains(b['id'])).toList();
  }

  final RewardedAdManager adManager = RewardedAdManager();

  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    _loadAdWatchedStatus();
    // Load initial data
    _loadInitialData();
    _loadNotificationPreference(); // Add this line
    SubscriptionManager.subscriptionStatus.addListener(_onSubscriptionChanged);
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

  void _onSubscriptionChanged() {
    // Update UI when subscription status changes
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadInitialData() async {
    // Step 2: Check if match is live → refresh in background
    final String status =
        widget.initialData['status']?.toString().toUpperCase() ?? 'NS';

    // If match is live (1H or 2H), fetch fresh data immediately
    if (status == '1H' || status == '2H') {
      print("🔄 Live match detected (1H/2H) → fetching fresh data");
      await _fetchFixtureDetails(forceRefresh: true);
    } else {
      // For NS, FT, HT, etc. → use initialData first, then background refresh if needed
      setState(() {
        _details = Map<String, dynamic>.from(widget.initialData);
        _isLoadingDetails = false;
      });

      // Optional: Still do a silent background refresh for non-live matches
      _fetchFixtureDetailsInBackground();
    }
  }

  Future<void> _fetchFixtureDetails({bool forceRefresh = false}) async {
    final box = Hive.box('fixturesDetailsBox');
    final String key = 'fixture_${widget.fixtureId}';

    // 1. If not forcing refresh, try cache first
    if (!forceRefresh && box.containsKey(key)) {
      final dynamic rawCached = box.get(key);
      if (rawCached is Map) {
        setState(() {
          _details = Map<String, dynamic>.from(rawCached);
          _isLoadingDetails = false;
        });
        print('✅ Loaded from cache');
        return;
      }
    }

    // 2. Use initialData as immediate fallback if no cache
    if (_details == null && widget.initialData.isNotEmpty) {
      setState(() {
        _details = Map<String, dynamic>.from(widget.initialData);
        _isLoadingDetails = false;
      });
    }

    // 3. Fetch fresh data from API
    if (!mounted) return;

    setState(() {
      _isLoadingDetails = true;
      _error = null;
    });

    try {
      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}/fixture-details/${widget.fixtureId}',
            ),
          )
          .timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);

        if (decoded is Map<String, dynamic>) {
          final data = decoded;

          // 🔥 IMPORTANT: Always cache the fresh data
          await box.put(key, data);

          setState(() {
            _details = data;
            _isLoadingDetails = false;
          });

          print('✅ Fetched fresh data and cached it');
        } else {
          throw Exception('Invalid response format');
        }
      } else {
        setState(() {
          _error = 'Server error: ${response.statusCode}';
          _isLoadingDetails = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = forceRefresh ? 'Failed to refresh details' : null;
          _isLoadingDetails = false;
        });
      }
      debugPrint('Fetch error: $e');
    }
  }

  // Background fetch (silent)
  Future<void> _fetchFixtureDetailsInBackground() async {
    await _fetchFixtureDetails(forceRefresh: false);
  }

  // Pull to refresh
  Future<void> _onRefresh() async {
    setState(() => _isLoading = true);
    await _fetchFixtureDetails(forceRefresh: true);
    setState(() => _isLoading = false);
  }

  @override
  void dispose() {
    _tabController.dispose();
    SubscriptionManager.subscriptionStatus.removeListener(
      _onSubscriptionChanged,
    );

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fixture = _details?['fixture'] ?? {};

    List<dynamic> table =
        (_details?['standings'] is List &&
            _details?['standings']?.isNotEmpty == true &&
            _details?['standings']?[0]?['league']?['standings'] is List &&
            _details?['standings']?[0]?['league']?['standings']?.isNotEmpty ==
                true)
        ? _details!['standings'][0]['league']['standings'][0]
        : [];

    final homeTeam =
        fixture['home_team'] ?? widget.initialData['home_team'] ?? 'Home';
    final awayTeam =
        fixture['away_team'] ?? widget.initialData['away_team'] ?? 'Away';

    // Parse date/time
    DateTime? matchDateTime;
    try {
      matchDateTime = DateTime.parse(
        widget.initialData['match_datetime'] ?? '',
      );
    } catch (_) {}

    final matchTime = matchDateTime != null
        ? DateFormat('HH:mm').format(matchDateTime.toLocal())
        : '--:--';

    final matchDate = matchDateTime != null
        ? DateFormat('EEEE, d MMMM yyyy').format(matchDateTime.toLocal())
        : '--';
    print(_details?['away_form']);

    return Scaffold(
      backgroundColor: primary,
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF122E1D), Color(0xFF122E1D)],
            ),
          ),
        ),
        title: Column(
          children: [
            Text(
              widget.initialData['league'] ??
                  fixture['league']?['name'] ??
                  'Match Details',
              style: const TextStyle(fontSize: 16, color: white_100),
            ),
            Text(
              matchDate,
              style: const TextStyle(fontSize: 14, color: white_100),
            ),
            Text(
              matchTime,
              style: const TextStyle(
                fontSize: 14,
                color: white_100,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        iconTheme: const IconThemeData(color: secondary),
        backgroundColor: Colors.transparent,
        elevation: 0,
        // ✅ ADD NOTIFICATION ICON IN TRAIL
        actions: [_buildNotificationIcon()],
      ),
      body: Column(
        children: [
          // Fixed Header (not part of refresh)
          _matchFixtureHeader(homeTeam, awayTeam, matchTime, fixture),

          // TabBar (fixed)
          Container(
            color: primary,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: secondary,
              dividerColor: primary,
              unselectedLabelColor: white_100.withOpacity(0.7),
              indicatorColor: secondary,
              indicatorWeight: 3,
              tabs: const [
                Tab(text: "Prediction"),
                Tab(text: "Match Info"),
                Tab(text: "H2H"),
                Tab(text: "Line Up"),
                Tab(text: "Form"),
                Tab(text: "Table"),
                Tab(text: "Odds"),
              ],
            ),
          ),

          // Scrollable + Refreshable Tab Content
          Expanded(
            child: RefreshIndicator(
              color: secondary,
              onRefresh: () async {
                print('Refreshing fixture details...');
                await _fetchFixtureDetails(forceRefresh: true);
              },
              child: TabBarView(
                controller: _tabController,
                children: [
                  _matchInfoTab(fixture),
                  _eventsTab(_details?['events'] as List<dynamic>? ?? []),
                  _h2hTab(_details?['h2h'] as List<dynamic>? ?? []),
                  _lineupTab(_details?['lineups'] as List<dynamic>? ?? []),
                  _formTab({
                    'home_form': _details?['home_form'] ?? [],
                    'away_form': _details?['away_form'] ?? [],
                  }),
                  _tableTab(table, homeTeam, awayTeam),
                  _oddsTab(_details?['odds'] as List<dynamic>? ?? []),
                ],
              ),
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

  // Add these variables in your state class
  bool _notificationsEnabled = false;
  bool _isLoadingNotification = false;

  // Method to build notification icon
  Widget _buildNotificationIcon() {
    return Stack(
      children: [
        IconButton(
          icon: Icon(
            _notificationsEnabled
                ? Icons.notifications_active
                : Icons.notifications_off,
            color: _notificationsEnabled ? secondary : Colors.grey,
            size: 28,
          ),
          onPressed: _isLoadingNotification ? null : _toggleNotification,
        ),
        if (_isLoadingNotification)
          const Positioned(
            right: 8,
            top: 8,
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: secondary,
              ),
            ),
          ),
      ],
    );
  }

  // Method to toggle notification
  Future<void> _toggleNotification() async {
    setState(() {
      _isLoadingNotification = true;
    });

    try {
      final fixtureId = widget.fixtureId;

      if (_notificationsEnabled) {
        // Disable notifications
        await _disableNotificationForFixture(fixtureId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Notifications disabled for this match"),
            backgroundColor: Colors.orange,
          ),
        );
      } else {
        // Enable notifications
        await _enableNotificationForFixture(fixtureId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "🔔 Notifications enabled! You'll be reminded before the match.",
            ),
            backgroundColor: Colors.green,
          ),
        );
      }

      setState(() {
        _notificationsEnabled = !_notificationsEnabled;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error occured"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isLoadingNotification = false;
      });
    }
  }

 Future<void> _enableNotificationForFixture(int fixtureId) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('user_id');

    if (userId == null) {
      throw Exception("User not initialized");
    }

    final response = await http.post(
      Uri.parse("${ApiConfig.baseUrl}/notifications/enable-fixture"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "user_id": userId, // ✅ FIXED
        "fixture_id": fixtureId,
        "enabled": true,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to enable notification");
    }

    await prefs.setBool('notification_fixture_$fixtureId', true);
  }
  Future<void> _disableNotificationForFixture(int fixtureId) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('user_id');

    if (userId == null) {
      throw Exception("User not initialized");
    }

    await http.post(
      Uri.parse("${ApiConfig.baseUrl}/notifications/enable-fixture"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "user_id": userId, // ✅ FIXED
        "fixture_id": fixtureId,
        "enabled": false,
      }),
    );

    await prefs.remove('notification_fixture_$fixtureId');
  }

  // Load notification preference when page loads
  Future<void> _loadNotificationPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final fixtureId = widget.fixtureId;
    final enabled = prefs.getBool('notification_fixture_${fixtureId}') ?? false;

    setState(() {
      _notificationsEnabled = enabled;
    });
  }

  // ==================== MATCH FIXTURE HEADER ====================

  Widget _matchFixtureHeader(
    String home,
    String away,
    String time,
    Map fixture,
  ) {
    // Safe extraction of current fixture data
    Map<String, dynamic> currentFixture = {};

    if (_details?['fixture'] is Map) {
      currentFixture = Map<String, dynamic>.from(_details!['fixture']);
    } else if (widget.initialData.isNotEmpty) {
      currentFixture = Map<String, dynamic>.from(widget.initialData);
    }

    final String status = (currentFixture['status'] ?? 'NS')
        .toString()
        .toUpperCase();
    final bool isNotStarted = status == 'NS';
    final bool isFinished =
        status == 'FT' || status == 'AET' || status == 'PEN';
    final bool isLive = !isNotStarted && !isFinished;

    // SAFE SCORE EXTRACTION - Handle both Map and String types
    String homeScore = '';
    String awayScore = '';

    final scoreData = currentFixture['score'];

    if (scoreData is Map) {
      // If score is a Map (like {home: 2, away: 1})
      homeScore = scoreData['home']?.toString() ?? '';
      awayScore = scoreData['away']?.toString() ?? '';
    } else if (scoreData is String) {
      // If score is a String (like "2-1")
      final parts = scoreData.split(RegExp(r'[:\-]'));
      if (parts.length >= 2) {
        homeScore = parts[0].trim();
        awayScore = parts[1].trim();
      }
    }

    // Fallback to widget.initialData if still empty
    if (homeScore.isEmpty) {
      homeScore = widget.initialData['home_score']?.toString() ?? '';
    }
    if (awayScore.isEmpty) {
      awayScore = widget.initialData['away_score']?.toString() ?? '';
    }

    final int? homeScoreInt = int.tryParse(homeScore);
    final int? awayScoreInt = int.tryParse(awayScore);

    // Determine winner color
    Color homeScoreColor = Colors.white;
    Color awayScoreColor = Colors.white;

    if (isFinished && homeScoreInt != null && awayScoreInt != null) {
      if (homeScoreInt > awayScoreInt) {
        homeScoreColor = Colors.greenAccent;
      } else if (awayScoreInt > homeScoreInt) {
        awayScoreColor = Colors.greenAccent;
      }
    }

    final bool hasScore = homeScore.isNotEmpty && awayScore.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF122E1D), primary],
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Home Team
              _teamWidget(
                home,
                widget.initialData['home_logo'] ??
                    currentFixture['home_logo'] ??
                    '',
              ),

              // Center Column
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // === NS → Show only Time ===
                  if (isNotStarted)
                    Text(
                      time.isNotEmpty ? time : '--:--',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: white_100,
                      ),
                    )
                  // === Live or Finished → Show Score ===
                  else if (hasScore)
                    Text(
                      "$homeScore - $awayScore",
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: white_100,
                      ),
                    )
                  // Fallback
                  else
                    Text(
                      time.isNotEmpty ? time : '--:--',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: white_100,
                      ),
                    ),

                  const SizedBox(height: 6),

                  // Show Status only when match has started
                  if (!isNotStarted)
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: status == 'FT' ? Colors.greenAccent : secondary,
                      ),
                    ),
                ],
              ),

              // Away Team
              _teamWidget(
                away,
                widget.initialData['away_logo'] ??
                    currentFixture['away_logo'] ??
                    '',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ====================== TAB CONTENTS ======================
  Widget _matchInfoTab(Map fixture) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _predictionCard(
            widget.initialData,
            _details?['odds'] as List<dynamic>? ?? [],
          ),
        ],
      ),
    );
  }

  Widget _buildDoubleChanceOddsSimple(List<dynamic> oddsData) {
    if (oddsData.isEmpty) {
      return const SizedBox.shrink();
    }

    // Parse double chance odds
    Map<String, String> doubleChance = {};

    try {
      if (oddsData.isNotEmpty &&
          oddsData[0]['bookmakers'] != null &&
          oddsData[0]['bookmakers'].isNotEmpty) {
        final bets = oddsData[0]['bookmakers'][0]['bets'];
        if (bets != null) {
          final doubleChanceBet = bets.firstWhere(
            (b) => b['id'] == 12,
            orElse: () => null,
          );

          if (doubleChanceBet != null && doubleChanceBet['values'] != null) {
            for (var value in doubleChanceBet['values']) {
              String label = value['value'] ?? '';
              String odd = value['odd'] ?? '';

              if (label == 'Home/Draw') doubleChance['1X'] = odd;
              if (label == 'Home/Away') doubleChance['12'] = odd;
              if (label == 'Draw/Away') doubleChance['X2'] = odd;
            }
          }
        }
      }
    } catch (e) {
      print("Error parsing double chance odds: $e");
      return const SizedBox.shrink();
    }

    if (doubleChance.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Text(
            "Double Chance Pick",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: white_100,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildDoubleChanceCard("1X", doubleChance['1X'] ?? '-'),
              const SizedBox(width: 8),
              _buildDoubleChanceCard("12", doubleChance['12'] ?? '-'),
              const SizedBox(width: 8),
              _buildDoubleChanceCard("X2", doubleChance['X2'] ?? '-'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDoubleChanceCard(String label, String odd) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color.fromARGB(0, 22, 45, 62),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: secondary.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: white_100,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              odd,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _h2hTab(List<dynamic> h2h) {
    String _monthName(int month) {
      const months = [
        "Jan",
        "Feb",
        "Mar",
        "Apr",
        "May",
        "Jun",
        "Jul",
        "Aug",
        "Sep",
        "Oct",
        "Nov",
        "Dec",
      ];
      return months[month - 1];
    }

    if (h2h.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sports_score, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              "No H2H data available",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ],
        ),
      );
    }

    // Calculate wins safely with proper type casting
    int homeWins = 0;
    int awayWins = 0;
    int draws = 0;
    int totalGoalsHome = 0;
    int totalGoalsAway = 0;

    for (var match in h2h) {
      final homeGoalsDynamic = match['goals']?['home'];
      final awayGoalsDynamic = match['goals']?['away'];

      // Convert to int safely
      final int homeGoals = homeGoalsDynamic != null
          ? (homeGoalsDynamic is int
                ? homeGoalsDynamic
                : (homeGoalsDynamic as num).toInt())
          : 0;
      final int awayGoals = awayGoalsDynamic != null
          ? (awayGoalsDynamic is int
                ? awayGoalsDynamic
                : (awayGoalsDynamic as num).toInt())
          : 0;

      if (homeGoals > awayGoals) {
        homeWins++;
      } else if (awayGoals > homeGoals) {
        awayWins++;
      } else {
        draws++;
      }

      totalGoalsHome += homeGoals;
      totalGoalsAway += awayGoals;
    }

    // Safe extraction of first match for summary
    final firstMatch = h2h.isNotEmpty ? h2h.first : null;
    final homeTeam = firstMatch?['teams']?['home'] ?? {};
    final awayTeam = firstMatch?['teams']?['away'] ?? {};

    final totalMatches = h2h.length;
    final homeWinRate = totalMatches > 0
        ? (homeWins / totalMatches * 100).round()
        : 0;
    final drawRate = totalMatches > 0
        ? (draws / totalMatches * 100).round()
        : 0;
    final awayWinRate = totalMatches > 0
        ? (awayWins / totalMatches * 100).round()
        : 0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          // STATS SUMMARY CARD
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: secondary.withOpacity(0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Title
                const Row(
                  children: [
                    Icon(Icons.analytics, size: 20, color: secondary),
                    SizedBox(width: 8),
                    Text(
                      "HEAD TO HEAD STATS",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: secondary,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Stats Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // Home Stats
                    Column(
                      children: [
                        _safeNetworkImage(homeTeam['logo'], size: 40),
                        const SizedBox(height: 8),
                        Text(
                          "$homeWins",
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.greenAccent,
                          ),
                        ),
                        Text(
                          "Wins ($homeWinRate%)",
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "$totalGoalsHome goals",
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),

                    // Draws
                    Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.remove,
                            color: Colors.grey,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "$draws",
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          "Draws ($drawRate%)",
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),

                    // Away Stats
                    Column(
                      children: [
                        _safeNetworkImage(awayTeam['logo'], size: 40),
                        const SizedBox(height: 8),
                        Text(
                          "$awayWins",
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.orangeAccent,
                          ),
                        ),
                        Text(
                          "Wins ($awayWinRate%)",
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "$totalGoalsAway goals",
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // MATCH HISTORY TITLE
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.history, size: 18, color: secondary),
                const SizedBox(width: 8),
                const Text(
                  "MATCH HISTORY",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: secondary,
                    letterSpacing: 1,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    "$totalMatches matches",
                    style: const TextStyle(fontSize: 10, color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),

          // MATCH LIST - No longer wrapped in Expanded
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: h2h.length,
            itemBuilder: (context, index) {
              final match = h2h[index];
              final isLastItem = index == h2h.length - 1;

              final home = match['teams']?['home'] ?? {};
              final away = match['teams']?['away'] ?? {};

              // Safely extract and convert scores
              final homeGoalsDynamic = match['goals']?['home'];
              final awayGoalsDynamic = match['goals']?['away'];

              final int homeGoals = homeGoalsDynamic != null
                  ? (homeGoalsDynamic is int
                        ? homeGoalsDynamic
                        : (homeGoalsDynamic as num).toInt())
                  : -1;
              final int awayGoals = awayGoalsDynamic != null
                  ? (awayGoalsDynamic is int
                        ? awayGoalsDynamic
                        : (awayGoalsDynamic as num).toInt())
                  : -1;

              final league = match['league'] ?? {};
              final fixture = match['fixture'] ?? {};

              // Determine winner
              bool isHomeWin = false;
              bool isAwayWin = false;
              bool isDraw = false;

              if (homeGoals >= 0 && awayGoals >= 0) {
                if (homeGoals > awayGoals) {
                  isHomeWin = true;
                } else if (awayGoals > homeGoals) {
                  isAwayWin = true;
                } else {
                  isDraw = true;
                }
              }

              // Safe date formatting
              String formattedDate = "—";
              if (fixture['date'] != null) {
                try {
                  final dt = DateTime.parse(fixture['date']);
                  formattedDate =
                      "${dt.day} ${_monthName(dt.month)} ${dt.year}";
                } catch (_) {}
              }

              return Container(
                margin: EdgeInsets.only(bottom: isLastItem ? 0 : 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isHomeWin
                        ? Colors.greenAccent.withOpacity(0.3)
                        : isAwayWin
                        ? Colors.orangeAccent.withOpacity(0.3)
                        : Colors.white.withOpacity(0.1),
                    width: isHomeWin || isAwayWin ? 1.5 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // League + Date
                      Row(
                        children: [
                          if (league['logo'] != null)
                            Image.network(
                              league['logo'],
                              height: 14,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox(height: 14),
                            ),
                          const SizedBox(width: 6),
                          Text(
                            league['name'] ?? "",
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              formattedDate,
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      // Match Row
                      Row(
                        children: [
                          // Home Team
                          Expanded(
                            flex: 2,
                            child: Row(
                              children: [
                                _safeNetworkImage(home['logo'], size: 28),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    home['name'] ?? 'Home',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isHomeWin
                                          ? Colors.greenAccent
                                          : white_100,
                                      fontWeight: isHomeWin
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Score
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withOpacity(0.1),
                                  Colors.white.withOpacity(0.05),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isHomeWin
                                    ? Colors.greenAccent.withOpacity(0.3)
                                    : isAwayWin
                                    ? Colors.orangeAccent.withOpacity(0.3)
                                    : Colors.white.withOpacity(0.1),
                              ),
                            ),
                            child: Text(
                              (homeGoals >= 0 && awayGoals >= 0)
                                  ? "$homeGoals - $awayGoals"
                                  : "—",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isHomeWin
                                    ? Colors.greenAccent
                                    : isAwayWin
                                    ? Colors.orangeAccent
                                    : white_100,
                              ),
                            ),
                          ),

                          // Away Team
                          Expanded(
                            flex: 2,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Text(
                                    away['name'] ?? 'Away',
                                    textAlign: TextAlign.right,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isAwayWin
                                          ? Colors.orangeAccent
                                          : white_100,
                                      fontWeight: isAwayWin
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _safeNetworkImage(away['logo'], size: 28),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Winner indicator
                      if (isHomeWin || isAwayWin)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      (isHomeWin
                                              ? Colors.greenAccent
                                              : Colors.orangeAccent)
                                          .withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  isHomeWin
                                      ? "🏆 ${home['name']} won"
                                      : "🏆 ${away['name']} won",
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: isHomeWin
                                        ? Colors.greenAccent
                                        : Colors.orangeAccent,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _tableTab(List<dynamic> table, String homeTeam, String awayTeam) {
    if (table.isEmpty) {
      return const Center(
        child: Text("No table available", style: TextStyle(color: Colors.grey)),
      );
    }

    return Column(
      children: [
        // HEADER ROW
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          color: primary.withOpacity(0.2),
          child: Row(
            children: const [
              SizedBox(
                width: 30,
                child: Text(
                  "#",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: secondary,
                  ),
                ),
              ),
              SizedBox(width: 34), // logo space
              Expanded(
                child: Text(
                  "Team",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: white_100,
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  "MP",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: white_100),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  "GD",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: white_100),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  "Pts",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: white_100),
                ),
              ),
            ],
          ),
        ),

        // TABLE LIST
        Expanded(
          child: ListView.builder(
            itemCount: table.length,
            itemBuilder: (context, index) {
              final team = table[index];

              // Safe data extraction
              final String name =
                  team?['team']?['name']?.toString() ?? 'Unknown Team';
              final String logoUrl = team?['team']?['logo']?.toString() ?? '';
              final int rank = team?['rank'] ?? 0;
              final int played = team?['all']?['played'] ?? 0;
              final int gd = team?['goalsDiff'] ?? 0;
              final int pts = team?['points'] ?? 0;

              final bool isHighlighted = name == homeTeam || name == awayTeam;

              return Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 8,
                ),
                color: isHighlighted
                    ? secondary.withOpacity(0.15)
                    : Colors.transparent,
                child: Row(
                  children: [
                    // Rank
                    SizedBox(
                      width: 30,
                      child: Text(
                        "$rank",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color.fromARGB(255, 199, 199, 199),
                        ),
                      ),
                    ),

                    // Logo with error handling
                    SizedBox(
                      width: 34,
                      child: logoUrl.isNotEmpty
                          ? Image.network(
                              logoUrl,
                              height: 22,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Icon(
                                  Icons.shield_outlined,
                                  size: 22,
                                  color: Colors.grey,
                                );
                              },
                              loadingBuilder:
                                  (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return const SizedBox(
                                      height: 4,
                                      width: 4,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    );
                                  },
                            )
                          : const Icon(
                              Icons.shield_outlined,
                              size: 22,
                              color: Colors.grey,
                            ),
                    ),

                    const SizedBox(width: 8),

                    // Team Name
                    Expanded(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: white_100,
                          fontWeight: isHighlighted
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                    ),

                    // MP
                    SizedBox(
                      width: 40,
                      child: Text(
                        "$played",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color.fromARGB(255, 199, 199, 199),
                        ),
                      ),
                    ),

                    // GD
                    SizedBox(
                      width: 40,
                      child: Text(
                        "$gd",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color.fromARGB(255, 199, 199, 199),
                        ),
                      ),
                    ),

                    // Points
                    SizedBox(
                      width: 40,
                      child: Text(
                        "$pts",
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: white_100,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _oddsTab(List odds) {
    List<dynamic> _extractBets(List odds) {
      if (odds.isEmpty) return [];

      return odds[0]['bookmakers']?[0]?['bets'] ?? [];
    }

    final bets = _extractBets(odds);

    if (bets.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sports_score, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              "No odds available",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
            SizedBox(height: 8),
            Text(
              "Check back closer to match time",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return DefaultTabController(
      length: 6,
      child: Column(
        children: [
          // Custom styled TabBar
          TabBar(
            isScrollable: true,
            dividerColor: Colors.transparent,
            unselectedLabelColor: Colors.white54,
            labelColor: secondary,
            indicatorColor: secondary,

            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.normal,
            ),
            tabs: const [
              Tab(text: "Overview"),
              Tab(text: "Goals"),
              Tab(text: "HT/FT"),
              Tab(text: "BTS"),
              Tab(text: "Handicap"),
              Tab(text: "Correct Score"),
            ],
          ),

          const SizedBox(height: 8),

          Expanded(
            child: TabBarView(
              children: [
                _buildOddsList(_filterBets(bets, [1, 2, 3, 4])),
                _buildOddsList(_filterBets(bets, [5, 6, 26])),
                _buildOddsList(_filterBets(bets, [7])),
                _buildOddsList(_filterBets(bets, [8, 27, 28, 29, 30])),
                _buildOddsList(_filterBets(bets, [9])),
                _buildOddsList(_filterBets(bets, [10])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper method to build odds list with styling
  Widget _buildOddsList(List bets) {
    if (bets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.info_outline, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              "No odds available for this category",
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: bets.length,
      itemBuilder: (context, index) {
        final bet = bets[index];
        final String betName = bet['name'] ?? '';
        final List<dynamic> values = bet['values'] ?? [];

        return TweenAnimationBuilder(
          tween: Tween<double>(begin: 0, end: 1),
          duration: Duration(milliseconds: 300 + (index * 50)),
          builder: (context, double value, child) {
            return Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, 20 * (1 - value)),
                child: child,
              ),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withOpacity(0.08),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Bet Name Header
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        secondary.withOpacity(0.15),
                        secondary.withOpacity(0.05),
                      ],
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          color: secondary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          betName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: secondary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${values.length} options',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Odds Values
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: values.map((value) {
                      final String label = value['value'] ?? '';
                      final String odd = value['odd'] ?? '';

                      return Container(
                        width:
                            (MediaQuery.of(context).size.width - 56) / 2 - 10,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.03),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _formatBetLabel(label),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: secondary.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: secondary.withOpacity(0.3),
                                ),
                              ),
                              child: Text(
                                odd,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: secondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Helper to format bet labels
  String _formatBetLabel(String label) {
    // Common replacements for better display
    final Map<String, String> replacements = {
      'Home': '🏠 Home',
      'Draw': '🤝 Draw',
      'Away': '✈️ Away',
      'Over': '📈 Over',
      'Under': '📉 Under',
      'Yes': '✅ Yes',
      'No': '❌ No',
      '&': '&',
    };

    String formatted = label;
    replacements.forEach((key, value) {
      formatted = formatted.replaceAll(key, value);
    });

    return formatted;
  }

  Widget _teamWidget(String name, String logoUrl) {
    return Column(
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: Colors.white.withOpacity(0.1),
          child: logoUrl.isNotEmpty
              ? Image.network(
                  logoUrl,
                  width: 55,
                  height: 55,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    // Fallback when image fails to load
                    return const Icon(
                      Icons.shield_outlined,
                      size: 40,
                      color: Colors.grey,
                    );
                  },
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) {
                      return child;
                    }
                    // Show a nice loading indicator while image is loading
                    return const SizedBox(
                      width: 4,
                      height: 4,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: white_100,
                      ),
                    );
                  },
                )
              : const Icon(Icons.shield_outlined, size: 40, color: Colors.grey),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: 110,
          child: Text(
            name.isNotEmpty ? name : 'Unknown Team',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: white_100,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // Add these variables in your StatefulWidget class
  bool _hasWatchedAd = false;
  bool _isLoadingAd = false;

  Widget _predictionCard(Map<String, dynamic> data, List<dynamic> odds) {
    final String prediction = data['prediction'] ?? "No prediction";

    // ✅ FIX: Convert odd to String safely
    final String odd = data['odd']?.toString() ?? '-';
    final bool isPremium =
        data['protip'] == 'premium' || data['source'] == 'pro_tips';

    final String homeTeam = data['home_team'] ?? '';
    final String awayTeam = data['away_team'] ?? '';
    final String homeLogo = data['home_logo'] ?? '';
    final String awayLogo = data['away_logo'] ?? '';

    // Determine which team to highlight
    String highlightedTeam = '';
    String highlightedLogo = '';
    String predictionType = '';

    final String upperPrediction = prediction.toUpperCase();

    if (upperPrediction.contains('HOME')) {
      highlightedTeam = homeTeam;
      highlightedLogo = homeLogo;
      predictionType = '🏠 HOME WIN';
    } else if (upperPrediction.contains('AWAY')) {
      highlightedTeam = awayTeam;
      highlightedLogo = awayLogo;
      predictionType = '✈️ AWAY WIN';
    } else if (upperPrediction.contains('DRAW')) {
      predictionType = '🤝 DRAW';
    }

    // If ad not watched yet, show ad requirement
    if (!_hasWatchedAd) {
      return _buildAdRequirementCard(isPremium);
    }

    // After ad is watched, show prediction (both free and premium)
    if (!isPremium) {
      return _buildPredictionContent(
        predictionType: predictionType,
        highlightedTeam: highlightedTeam,
        highlightedLogo: highlightedLogo,
        prediction: prediction,
        odd: odd,
        isPremium: false,
      );
    }

    return _buildPredictionContent(
      predictionType: predictionType,
      highlightedTeam: highlightedTeam,
      highlightedLogo: highlightedLogo,
      prediction: prediction,
      odd: odd,
      odds: odds,
      isPremium: true,
    );
  }

  // Ad Requirement Card (One ad unlocks everything)
  Widget _buildAdRequirementCard(bool isPremium) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.blue.withOpacity(0.3), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Icon
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.blue.withOpacity(0.2),
                    Colors.blue.withOpacity(0.1),
                  ],
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.blue.withOpacity(0.5),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.play_circle_filled,
                size: 35,
                color: Colors.blue,
              ),
            ),

            const SizedBox(height: 16),

            Text(
              isPremium ? "🎯 Locked Prediction" : "🔮 Match Prediction",
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: white_100,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 10),

            Text(
              isPremium
                  ? "Watch a short ad to unlock this premium prediction!"
                  : "Watch a short ad to reveal today's match prediction!",
              style: TextStyle(color: white_100.withOpacity(0.7), fontSize: 13),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            // Benefit badges - Wrap for small screens
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildBenefitChip(Icons.check_circle, "Free"),
                _buildBenefitChip(Icons.stars, "Premium Tips"),
                _buildBenefitChip(Icons.trending_up, "High Odds"),
              ],
            ),

            const SizedBox(height: 24),

            // Watch Ad Button
            _isLoadingAd
                ? const CircularProgressIndicator(color: Colors.blue)
                : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _watchAdToUnlockPrediction,
                      icon: const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 16,
                      ),
                      label: const Text(
                        "Watch Video Ad to Unlock",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                    ),
                  ),

            const SizedBox(height: 16),

            // Small info text
            Text(
              "✓ Subscribe to unlock all predictions\n✓ Removes all ads\n✓ Supports free content",
              style: TextStyle(color: white_100.withOpacity(0.4), fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: Colors.blue),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(color: Colors.white70, fontSize: 9),
          ),
        ],
      ),
    );
  }

  // Unified prediction content (works for both free and premium)
  // Unified prediction content (works for both free and premium)
  Widget _buildPredictionContent({
    required String predictionType,
    required String highlightedTeam,
    required String highlightedLogo,
    required String prediction,
    required String odd,
    List<dynamic>? odds,
    bool isPremium = false,
  }) {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      builder: (context, double value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 50 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isPremium
                ? [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)]
                : [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isPremium
                ? Colors.amber.withOpacity(0.3)
                : secondary.withOpacity(0.3),
            width: isPremium ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isPremium
                  ? Colors.amber.withOpacity(0.2)
                  : Colors.black.withOpacity(0.3),
              blurRadius: isPremium ? 15 : 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // Premium badge if premium
              if (isPremium)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.amber, Colors.orange],
                      ),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                        topRight: Radius.circular(24),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.stars, color: Colors.white, size: 14),
                        SizedBox(width: 4),
                        Text(
                          "PREMIUM",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // "Ad Watched" badge
              Positioned(
                top: 12,
                right: isPremium ? 100 : 12,
                left: isPremium ? null : 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        "Ad Watched",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Prediction Type Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isPremium
                              ? [
                                  Colors.amber.withOpacity(0.2),
                                  Colors.amber.withOpacity(0.1),
                                ]
                              : [
                                  secondary.withOpacity(0.2),
                                  secondary.withOpacity(0.1),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isPremium
                              ? Colors.amber.withOpacity(0.5)
                              : secondary.withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        predictionType,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isPremium ? Colors.amber : secondary,
                          letterSpacing: 1,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Team Logo + Name (if applicable)
                    if (highlightedTeam.isNotEmpty)
                      Column(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: isPremium
                                    ? [
                                        Colors.amber.withOpacity(0.3),
                                        Colors.amber.withOpacity(0.1),
                                      ]
                                    : [
                                        secondary.withOpacity(0.3),
                                        secondary.withOpacity(0.1),
                                      ],
                              ),
                              border: Border.all(
                                color: isPremium
                                    ? Colors.amber.withOpacity(0.5)
                                    : secondary.withOpacity(0.5),
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: highlightedLogo.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(40),
                                      child: Image.network(
                                        highlightedLogo,
                                        width: 60,
                                        height: 60,
                                        fit: BoxFit.contain,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                              return Icon(
                                                Icons.sports_soccer,
                                                size: 40,
                                                color: isPremium
                                                    ? Colors.amber
                                                    : secondary,
                                              );
                                            },
                                      ),
                                    )
                                  : Icon(
                                      Icons.sports_soccer,
                                      size: 40,
                                      color: isPremium
                                          ? Colors.amber
                                          : secondary,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            highlightedTeam,
                            style: const TextStyle(
                              fontSize: 18,
                              color: white_100,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),

                    const SizedBox(height: 24),

                    // Main Prediction
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isPremium
                              ? [
                                  Colors.amber.withOpacity(0.15),
                                  Colors.amber.withOpacity(0.05),
                                ]
                              : [
                                  secondary.withOpacity(0.15),
                                  secondary.withOpacity(0.05),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isPremium
                              ? Colors.amber.withOpacity(0.3)
                              : secondary.withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        prediction,
                        style: TextStyle(
                          fontSize: 22,
                          color: isPremium ? Colors.amber : secondary,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Odds
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.trending_up,
                            size: 16,
                            color: isPremium ? Colors.amber : secondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Odds",
                            style: TextStyle(
                              fontSize: 14,
                              color: white_100.withOpacity(0.7),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 1,
                            height: 20,
                            color: Colors.white.withOpacity(0.2),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            odd,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: isPremium ? Colors.amber : secondary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ✅ DOUBLE CHANCE ODDS (Added here)
                    _buildDoubleChanceOddsSimple(odds ?? []),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Video Ad Watching Method (One ad unlocks everything)
  Future<void> _watchAdToUnlockPrediction() async {
    setState(() {
      _isLoadingAd = true;
    });

    // ✅ Skip ad if user is subscribed
    if (SubscriptionManager.subscriptionStatus.value) {
      debugPrint('User subscribed – skipping ad, unlocking directly');
      _handleAdWatched();
      setState(() {
        _isLoadingAd = false;
      });
      return;
    }

    int maxRetries = 3;
    int retryCount = 0;

    void tryLoadAd() {
      if (adManager.isAdReady) {
        adManager.showAd(
          () {
            // On ad completion
            _handleAdWatched();
          },
          () => _showSnackbar(
            context,
            'Ad failed to show. Please try again later.',
          ),
        );
      } else {
        _showLoadingDialog(context);

        adManager.loadAdWithCallback((success) {
          Navigator.pop(context);

          if (success) {
            adManager.showAd(
              () {
                _handleAdWatched();
              },
              () => _showSnackbar(
                context,
                'Ad failed to show. Please try again.',
              ),
            );
          } else {
            retryCount++;
            if (retryCount < maxRetries) {
              _showSnackbar(
                context,
                'Ad not ready. Retrying... ($retryCount/$maxRetries)',
              );
              Future.delayed(const Duration(seconds: 2), tryLoadAd);
            } else {
              _showSnackbar(
                context,
                'No ad available after $maxRetries attempts. Please try later.',
              );
              setState(() {
                _isLoadingAd = false;
              });
            }
          }
        });
      }
    }

    try {
      tryLoadAd();
    } catch (e) {
      setState(() {
        _isLoadingAd = false;
      });
      print("Error showing ad: $e");

      // For testing without ads - REMOVE IN PRODUCTION
      _handleAdWatched();
    }
  }

  void _showSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showLoadingDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          const Center(child: CircularProgressIndicator(color: Colors.amber)),
    );
  }

  void _handleAdWatched() {
    setState(() {
      _hasWatchedAd = true;
      _isLoadingAd = false;
    });

    // Save to shared preferences so user doesn't need to rewatch
    _saveAdWatchedStatus();

    // Show success message
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("✓ Ad watched! Predictions unlocked!"),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _saveAdWatchedStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final fixtureId = widget.fixtureId;
    await prefs.setBool('ad_watched_${fixtureId}', true);
  }

  Future<void> _loadAdWatchedStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final fixtureId = widget.fixtureId;
    final watched = prefs.getBool('ad_watched_${fixtureId}') ?? false;

    setState(() {
      _hasWatchedAd = watched;
    });
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  // Widget _buildOddsList(List bets) {
  //   if (bets.isEmpty) {
  //     return const Center(
  //       child: Text("No data", style: TextStyle(color: Colors.grey)),
  //     );
  //   }

  //   return ListView.builder(
  //     padding: const EdgeInsets.all(10),
  //     itemCount: bets.length,
  //     itemBuilder: (context, index) {
  //       final bet = bets[index];

  //       return Column(
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           // 🔥 TITLE
  //           Text(
  //             bet['name'] ?? '',
  //             style: const TextStyle(
  //               fontWeight: FontWeight.bold,
  //               fontSize: 14,
  //               color: white_100,
  //             ),
  //           ),

  //           const SizedBox(height: 8),

  //           // 🔥 VALUES CONTAINER
  //           _buildValues(bet['values'] ?? []),

  //           const SizedBox(height: 16),
  //         ],
  //       );
  //     },
  //   );
  // }

  Widget _buildValues(List values) {
    if (values.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          "No odds available",
          style: TextStyle(color: white_100),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map<Widget>((v) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: offbutton,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                v['value'] ?? '',
                style: const TextStyle(fontSize: 16, color: white_100),
              ),
              const SizedBox(height: 12),
              Text(
                v['odd'] ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: secondary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _lineupTab(List<dynamic> lineups) {
    if (lineups.isEmpty || lineups.length < 2) {
      return const Center(
        child: Text(
          "No lineup available",
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    final home = lineups[0];
    final away = lineups[1];
    final homeLogo = widget.initialData['home_logo'] ?? '';
    final awayLogo = widget.initialData['away_logo'] ?? '';

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [primaryGradient, const Color(0xFF122E1D)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                // Home Team Lineup
                _teamHeader(home, homeLogo),
                const SizedBox(height: 10),
                _pitchTeam(home, true),
                const SizedBox(height: 20),
                _buildSubstitutes(home),
                const SizedBox(height: 30),
                const Divider(color: Color.fromARGB(255, 143, 140, 140)),
                // Away Team Lineup
                _teamHeader(away, awayLogo),
                const SizedBox(height: 10),
                _pitchTeam(away, false),
                const SizedBox(height: 20),
                _buildSubstitutes(away),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Team Header with formation and coach
  Widget _teamHeader(Map team, String logoUrl) {
    final String teamName = team['team'] ?? '';
    final String formation = team['formation'] ?? '';
    final String coach = team['coach'] ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top row - Logo + Team Name
        Row(
          children: [
            if (logoUrl.isNotEmpty)
              Image.network(
                logoUrl,
                width: 30,
                height: 30,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const SizedBox(width: 30, height: 30);
                },
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    teamName,
                    style: const TextStyle(
                      color: white_100,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (formation.isNotEmpty)
                    Text(
                      "Formation: $formation",
                      style: TextStyle(color: secondary, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),

        // Bottom row - Coach (on a new line for small screens)
        if (coach.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                "Coach: $coach",
                style: TextStyle(
                  color: white_100.withOpacity(0.7),
                  fontSize: 11,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // Player row widget
  Widget _buildPlayerRow(
    List<dynamic> players,
    String positionLabel,
    bool isHome,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          positionLabel,
          style: TextStyle(
            color: secondary,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: players.map((player) {
            final name = player['name'] ?? '';
            final number = player['number'];
            final displayName = name.length > 12
                ? '${name.substring(0, 10)}...'
                : name;

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isHome ? secondary : Colors.redAccent.withOpacity(0.5),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (number != null)
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: isHome ? secondary : Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$number',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  if (number != null) const SizedBox(width: 6),
                  Text(
                    displayName,
                    style: const TextStyle(color: white_100, fontSize: 12),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // Substitutes section
  Widget _buildSubstitutes(Map team) {
    final substitutes = team['substitutes'] as List<dynamic>? ?? [];

    if (substitutes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          "No substitutes listed",
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Substitutes",
          style: TextStyle(
            color: secondary,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: substitutes.map((player) {
            final name = player['name'] ?? 'Unknown';
            final number = player['number'];
            final pos = player['pos'] ?? '';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (number != null)
                    Text(
                      '$number.',
                      style: TextStyle(
                        color: secondary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  if (number != null) const SizedBox(width: 4),
                  Text(
                    name,
                    style: const TextStyle(color: white_100, fontSize: 12),
                  ),
                  if (pos.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(
                      '($pos)',
                      style: TextStyle(
                        color: white_100.withOpacity(0.5),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _pitchTeam(dynamic team, bool isHome) {
    final players = team['players'] ?? [];

    if (players.isEmpty) {
      return Container(
        height: 100,
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(
          child: Text("No lineup data", style: TextStyle(color: Colors.grey)),
        ),
      );
    }

    // Group players by position
    final Map<String, List<dynamic>> groupedPlayers = {
      'G': [], // Goalkeeper
      'D': [], // Defenders
      'M': [], // Midfielders
      'F': [], // Forwards
    };

    for (var player in players) {
      final pos = player['pos'] ?? '';
      if (pos == 'G')
        groupedPlayers['G']!.add(player);
      else if (pos == 'D')
        groupedPlayers['D']!.add(player);
      else if (pos == 'M')
        groupedPlayers['M']!.add(player);
      else if (pos == 'F')
        groupedPlayers['F']!.add(player);
      else
        groupedPlayers['M']!.add(player); // Default to midfield
    }

    // Order: Goalkeeper -> Defenders -> Midfielders -> Forwards
    final List<MapEntry<String, List<dynamic>>> order = [
      MapEntry('G', groupedPlayers['G']!),
      MapEntry('D', groupedPlayers['D']!),
      MapEntry('M', groupedPlayers['M']!),
      MapEntry('F', groupedPlayers['F']!),
    ];

    return Column(
      children: order.map((entry) {
        if (entry.value.isEmpty) return const SizedBox();

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              // Position label
              Text(
                _getPositionLabel(entry.key),
                style: TextStyle(
                  color: secondary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              // Players in this position
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: entry.value.map((player) {
                  final name = player['name'] ?? 'Unknown';
                  final number = player['number'];
                  final pos = player['pos'] ?? '';

                  return Container(
                    width: 70,
                    child: Column(
                      children: [
                        // Player circle with number
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isHome
                                  ? [secondary, secondary.withOpacity(0.7)]
                                  : [
                                      Colors.redAccent,
                                      Colors.redAccent.withOpacity(0.7),
                                    ],
                            ),
                            shape: BoxShape.circle,

                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              number != null ? '$number' : '?',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Player name
                        Text(
                          name.length > 10
                              ? '${name.substring(0, 8)}...'
                              : name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  String _getPositionLabel(String posCode) {
    switch (posCode) {
      case 'G':
        return 'GOALKEEPER';
      case 'D':
        return 'DEFENDERS';
      case 'M':
        return 'MIDFIELDERS';
      case 'F':
        return 'FORWARDS';
      default:
        return '';
    }
  }

  List<List<String>> splitPlayersByFormation(
    List<dynamic> players,
    String formation,
  ) {
    if (players.isEmpty || formation.isEmpty) return [];

    // ✅ CONVERT TO STRING LIST
    final List<String> playerList = players.map((e) => e.toString()).toList();

    final parts = formation.split('-').map(int.parse).toList();

    List<List<String>> lines = [];

    int index = 1;

    // Goalkeeper
    lines.add([playerList[0]]);

    for (int count in parts) {
      if (index + count <= playerList.length) {
        lines.add(playerList.sublist(index, index + count));
      }
      index += count;
    }

    return lines;
  }

  // ==================== MATCH EVENTS TAB ====================

  // ==================== MATCH EVENTS TAB ====================
  Widget _eventsTab(List<dynamic> events) {
    if (events.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.sports_score, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                "No events available yet",
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
              SizedBox(height: 8),
              Text(
                "Check back during the match",
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        final isLastItem = index == events.length - 1;

        // Handle time as integer directly
        final int elapsed = event['time'] is int
            ? event['time']
            : (event['time']?['elapsed'] ?? 0);

        // Handle extra time
        final int? extra =
            event['extra'] ??
            (event['time'] is Map ? event['time']['extra'] : null);

        final String eventType = event['type'] ?? '';
        final String detail = event['detail'] ?? '';
        final String comments = event['comments'] ?? '';

        final String teamName = event['team'] ?? '';
        final String playerName = event['player'] ?? 'Unknown Player';
        final String assistName = event['assist'] ?? '';

        final bool isHome = teamName == (widget.initialData['home_team'] ?? '');

        // Icon & Color based on event type
        IconData icon;
        Color color;
        String eventLabel;

        switch (eventType.toLowerCase()) {
          case 'goal':
            icon = Icons.sports_soccer;
            color = Colors.greenAccent;
            eventLabel = 'GOAL';
            break;
          case 'card':
            if (detail.toLowerCase().contains('yellow')) {
              icon = Icons.warning_amber;
              color = Colors.orangeAccent;
              eventLabel = 'YELLOW CARD';
            } else {
              icon = Icons.warning;
              color = Colors.redAccent;
              eventLabel = 'RED CARD';
            }
            break;
          case 'subst':
            icon = Icons.swap_horiz;
            color = Colors.blueAccent;
            eventLabel = 'SUBSTITUTION';
            break;
          case 'var':
            icon = Icons.video_camera_back;
            color = Colors.purpleAccent;
            eventLabel = 'VAR';
            break;
          default:
            icon = Icons.info_outline;
            color = Colors.white70;
            eventLabel = 'EVENT';
        }

        // Format time display
        String timeDisplay = "$elapsed'";
        if (extra != null && extra > 0) {
          timeDisplay = "$elapsed+$extra'";
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                isHome
                    ? secondary.withOpacity(0.1)
                    : Colors.redAccent.withOpacity(0.1),
                Colors.transparent,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: (isHome ? secondary : Colors.redAccent).withOpacity(0.2),
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              // Timeline connector line
              if (!isLastItem)
                Positioned(
                  left: 45,
                  top: 60,
                  bottom: -12,
                  child: Container(
                    width: 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          (isHome ? secondary : Colors.redAccent).withOpacity(
                            0.3,
                          ),
                          (isHome ? secondary : Colors.redAccent).withOpacity(
                            0.1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Time Column - Fixed width
                    SizedBox(
                      width: 50,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withOpacity(0.1),
                              Colors.white.withOpacity(0.05),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: color.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          timeDisplay,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // Event Icon - Fixed size
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            color.withOpacity(0.25),
                            color.withOpacity(0.1),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: color.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: eventType.toLowerCase() == 'goal'
                            ? TweenAnimationBuilder(
                                tween: Tween<double>(begin: 1, end: 1.2),
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeInOut,
                                builder: (context, double scale, child) {
                                  return Transform.scale(
                                    scale: scale,
                                    child: child,
                                  );
                                },
                                child: Icon(icon, color: color, size: 20),
                              )
                            : Icon(icon, color: color, size: 20),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // Event Content - Flexible (takes remaining space)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Team name and badge - Wrap for small screens
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                teamName,
                                style: TextStyle(
                                  color: isHome ? secondary : Colors.redAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: color.withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  eventLabel,
                                  style: TextStyle(
                                    color: color,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          // Main event text
                          Text(
                            _getEventDescription(
                              eventType,
                              playerName,
                              assistName,
                              detail,
                            ),
                            style: TextStyle(
                              color: white_100,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),

                          // Additional detail for cards
                          if (eventType.toLowerCase() == 'card' &&
                              detail.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  detail,
                                  style: TextStyle(
                                    color: color.withOpacity(0.8),
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ),

                          // Comments if any
                          if (comments.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline,
                                    size: 12,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      comments,
                                      style: const TextStyle(
                                        color: Colors.grey,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Team indicator dot - Fixed size, aligned at top
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: (isHome ? secondary : Colors.redAccent),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (isHome ? secondary : Colors.redAccent)
                                .withOpacity(0.5),
                            blurRadius: 4,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Helper function to format event description (simplified for small screens)
  String _getEventDescription(
    String eventType,
    String playerName,
    String assistName,
    String detail,
  ) {
    switch (eventType.toLowerCase()) {
      case 'goal':
        if (assistName.isNotEmpty && assistName != 'null') {
          return "⚽ $playerName\n🎯 Assist: $assistName";
        }
        return "⚽ $playerName";

      case 'card':
        if (detail.toLowerCase().contains('yellow')) {
          return "🟨 $playerName";
        } else if (detail.toLowerCase().contains('red')) {
          return "🟥 $playerName";
        }
        return "📋 $playerName";

      case 'subst':
        if (assistName.isNotEmpty && assistName != 'null') {
          return "🔄 $playerName → $assistName";
        }
        return "🔄 $playerName";

      case 'var':
        return "📹 $playerName";

      default:
        return playerName;
    }
  }

  Widget _formTab(Map<String, dynamic> formData) {
    final List<dynamic> homeForm =
        formData['home_form'] as List<dynamic>? ?? [];
    final List<dynamic> awayForm =
        formData['away_form'] as List<dynamic>? ?? [];

    if (homeForm.isEmpty && awayForm.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.analytics, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              "No form data available yet",
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
            SizedBox(height: 8),
            Text(
              "Check back after matches are played",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Home Team Form
          _buildTeamForm(
            teamName: widget.initialData['home_team'] ?? 'Home',
            logoUrl: widget.initialData['home_logo'] ?? '',
            formList: homeForm,
            isHome: true,
          ),

          const SizedBox(height: 16),

          // VS Divider
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Divider(
                    color: Colors.white.withOpacity(0.1),
                    thickness: 1,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: secondary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: secondary.withOpacity(0.3)),
                  ),
                  child: Text(
                    'VS',
                    style: TextStyle(
                      color: secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: Colors.white.withOpacity(0.1),
                    thickness: 1,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Away Team Form
          _buildTeamForm(
            teamName: widget.initialData['away_team'] ?? 'Away',
            logoUrl: widget.initialData['away_logo'] ?? '',
            formList: awayForm,
            isHome: false,
          ),
        ],
      ),
    );
  }

  // Helper for one team
  Widget _buildTeamForm({
    required String teamName,
    required String logoUrl,
    required List<dynamic> formList,
    required bool isHome,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Team Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  isHome
                      ? secondary.withOpacity(0.15)
                      : Colors.redAccent.withOpacity(0.15),
                  Colors.transparent,
                ],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                // Team Logo
                Container(
                  width: 44,
                  height: 44,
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
                    border: Border.all(
                      color: (isHome ? secondary : Colors.redAccent)
                          .withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: logoUrl.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.network(
                              logoUrl,
                              width: 32,
                              height: 32,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(
                                  Icons.sports_soccer,
                                  size: 24,
                                  color: isHome ? secondary : Colors.redAccent,
                                );
                              },
                            ),
                          )
                        : Icon(
                            Icons.sports_soccer,
                            size: 24,
                            color: isHome ? secondary : Colors.redAccent,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    teamName,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                // Form summary
                _buildFormSummary(formList, isHome),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Form List
          if (formList.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  "No recent form",
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: formList.length,
              itemBuilder: (context, index) {
                final match = formList[index];
                final isLastItem = index == formList.length - 1;

                // Extract all match details
                final String result = match['result'] ?? '';
                final String opponent = match['opponent'] ?? '';
                final String opponentLogo = match['opponent_logo'] ?? '';
                final String league = match['league'] ?? '';
                final String leagueLogo = match['league_logo'] ?? '';
                final String matchDate = match['date'] ?? '';
                final String matchTime = match['match_time'] ?? '';
                final String location = match['location'] ?? '';
                final int homeScore = match['home_score'] ?? 0;
                final int awayScore = match['away_score'] ?? 0;
                final String status = match['status'] ?? '';
                final String round = match['round'] ?? '';
                final int elapsed = match['elapsed'] ?? 0;

                Color resultColor = result == 'W'
                    ? Colors.greenAccent
                    : result == 'L'
                    ? Colors.redAccent
                    : Colors.orangeAccent;

                // Determine match display text
                String matchDisplay;
                if (location == 'home') {
                  matchDisplay = "vs $opponent";
                } else {
                  matchDisplay = "@ $opponent";
                }

                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    children: [
                      // League and Round Row
                      Row(
                        children: [
                          if (leagueLogo.isNotEmpty)
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Image.network(
                                  leagueLogo,
                                  width: 14,
                                  height: 14,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const SizedBox(
                                      width: 14,
                                      height: 14,
                                    );
                                  },
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              league,
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (round.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                round,
                                style: TextStyle(
                                  color: Colors.white38,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Main Match Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Result Box
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  resultColor.withOpacity(0.2),
                                  resultColor.withOpacity(0.1),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: resultColor.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                result,
                                style: TextStyle(
                                  color: resultColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          // Opponent Logo
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: opponentLogo.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(22),
                                      child: Image.network(
                                        opponentLogo,
                                        width: 32,
                                        height: 32,
                                        fit: BoxFit.contain,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                              return Icon(
                                                Icons.sports_soccer,
                                                size: 24,
                                                color: Colors.grey,
                                              );
                                            },
                                      ),
                                    )
                                  : Icon(
                                      Icons.sports_soccer,
                                      size: 24,
                                      color: Colors.grey,
                                    ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          // Match Details
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Opponent name
                                Text(
                                  opponent,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),

                                // Location and time row
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (location == 'home'
                                                    ? secondary
                                                    : Colors.redAccent)
                                                .withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            location == 'home'
                                                ? Icons.home
                                                : Icons.flight_takeoff,
                                            size: 10,
                                            color: location == 'home'
                                                ? secondary
                                                : Colors.redAccent,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            location == 'home'
                                                ? "Home"
                                                : "Away",
                                            style: TextStyle(
                                              color: location == 'home'
                                                  ? secondary
                                                  : Colors.redAccent,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.05),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.access_time,
                                            size: 10,
                                            color: Colors.white54,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            matchTime,
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 9,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                // Date
                                const SizedBox(height: 6),
                                Text(
                                  _formatMatchDate(matchDate),
                                  style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Score Badge
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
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
                                      resultColor.withOpacity(0.15),
                                      resultColor.withOpacity(0.05),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: resultColor.withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  "$homeScore-$awayScore",
                                  style: TextStyle(
                                    color: resultColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (status == "LIVE" && elapsed > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.green.withOpacity(0.3),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            color: Colors.green,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "$elapsed'",
                                          style: const TextStyle(
                                            color: Colors.green,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),

                      if (!isLastItem)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Divider(
                            color: Colors.white24,
                            height: 1,
                            thickness: 0.5,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // Helper: Build form summary
  Widget _buildFormSummary(List<dynamic> formList, bool isHome) {
    if (formList.isEmpty) return const SizedBox();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: formList.map((match) {
        final result = match['result'] ?? '';
        Color color = result == 'W'
            ? Colors.greenAccent
            : result == 'L'
            ? Colors.redAccent
            : Colors.orangeAccent;

        return Container(
          margin: const EdgeInsets.only(left: 6),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withOpacity(0.2), color.withOpacity(0.1)],
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.3), width: 1),
          ),
          child: Center(
            child: Text(
              result,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  String _formatMatchDate(String dateStr) {
    if (dateStr.isEmpty) return '';

    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Today';
      } else if (difference.inDays == 1) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} days ago';
      } else if (difference.inDays < 30) {
        return '${(difference.inDays / 7).floor()} weeks ago';
      } else {
        const months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        return '${months[date.month - 1]} ${date.day}, ${date.year}';
      }
    } catch (e) {
      return dateStr;
    }
  }

  Widget _safeNetworkImage(String? url, {double size = 24}) {
    if (url == null || url.isEmpty) {
      return Icon(Icons.shield_outlined, size: size, color: Colors.grey);
    }

    return Image.network(
      url,
      height: size,
      width: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Icon(Icons.shield_outlined, size: size, color: Colors.grey);
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return SizedBox(
          height: 4,
          width: 4,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: white_100.withOpacity(0.6),
          ),
        );
      },
    );
  }
}
