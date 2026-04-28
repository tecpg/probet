import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:onewinner/api/apiConfig.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/rewardedAdManager.dart';
import 'package:onewinner/screens/sports/prediction_details.dart';

class PremiumPredictionsScreen extends StatefulWidget {
  const PremiumPredictionsScreen({super.key});

  @override
  State<PremiumPredictionsScreen> createState() =>
      _PremiumPredictionsScreenState();
}

class _PremiumPredictionsScreenState extends State<PremiumPredictionsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _scrollController;
  late ScrollController _listScrollController;
  bool _isSubscribed = false;
  bool _isFullHistoryUnlocked = false;
  final RewardedAdManager adManager = RewardedAdManager();
  List<Map<String, dynamic>> todayPredictions = [];
  List<Map<String, dynamic>> previousGroups = [];

  bool isLoadingVip = true;
  bool isLoadingHistory = true;
  Timer? _timer;
  String updatesKey = 'vip_updates';

  // Add refresh state
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _listScrollController = ScrollController();
    adManager.loadAd();

    _scrollController = AnimationController(
      duration: const Duration(seconds: 35),
      vsync: this,
    )..repeat();

    _scrollController.addListener(() {
      if (_listScrollController.hasClients) {
        final maxScroll = _listScrollController.position.maxScrollExtent;
        final currentScroll = _listScrollController.offset;
        final newOffset = currentScroll + 0.8;
        if (newOffset < maxScroll) {
          _listScrollController.jumpTo(newOffset);
        } else {
          _listScrollController.jumpTo(0);
        }
      }
    });

    // 🔥 LOAD API DATA
    _loadVip();
    _loadVipHistory();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_hasLiveMatches()) {
        _checkVipUpdates();
      }
    });
  }

  bool _hasLiveMatches() {
    return todayPredictions.any(
      (m) => ['1H', '2H', 'HT', 'LIVE'].contains(m['status']),
    );
  }

  Future<void> _loadVip({bool forceRefresh = false}) async {
    final data = await ApiService.fetchVipTips(
      context,
      forceRefresh: forceRefresh,
    );

    if (mounted) {
      setState(() {
        todayPredictions = data;
        isLoadingVip = false;
      });
    }

    _checkVipUpdates();
  }

  Future<void> _loadVipHistory() async {
    final data = await ApiService.fetchVipHistory(context);

    if (!mounted) return;

    if (data.isNotEmpty) {
      print("First group date: ${data[0]['date']}");
      print("First group fixtures count: ${data[0]['fixtures'].length}");
      if (data[0]['fixtures'].isNotEmpty) {
        print("First fixture: ${data[0]['fixtures'][0]}");
      }
    }

    setState(() {
      previousGroups = data;
      isLoadingHistory = false;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  List<int> _getFixtureIds() {
    return todayPredictions.map<int>((e) => e['fixture_id']).toList();
  }

  Future<List<Map<String, dynamic>>> fetchVipUpdates(List<int> ids) async {
    final response = await http.post(
      Uri.parse("${ApiConfig.baseUrl}/fixtures/vip-updates"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(ids),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      return decoded
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    return [];
  }

  void _mergeUpdates(List<Map<String, dynamic>> updates) {
    bool changed = false;

    for (var update in updates) {
      final index = todayPredictions.indexWhere(
        (e) => e['fixture_id'] == update['fixture_id'],
      );

      if (index != -1) {
        final old = todayPredictions[index];

        if (old['home_score'] != update['home_score'] ||
            old['away_score'] != update['away_score'] ||
            old['status'] != update['status']) {
          todayPredictions[index]['home_score'] = update['home_score'];
          todayPredictions[index]['away_score'] = update['away_score'];
          todayPredictions[index]['status'] = update['status'];
          changed = true;
        }
      }
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  Future<void> _checkVipUpdates() async {
    final cached = _getCachedUpdates();

    if (cached.isNotEmpty) {
      _mergeUpdates(cached);
    }

    final ids = _getFixtureIds();
    final updates = await fetchVipUpdates(ids);

    if (updates.isEmpty) return;

    var box = Hive.box('fixturesBox');
    box.put('vip_updates', {
      "data": updates,
      "time": DateTime.now().toIso8601String(),
    });

    _mergeUpdates(updates);
  }

  List<Map<String, dynamic>> _getCachedUpdates() {
    var box = Hive.box('fixturesBox');

    if (!box.containsKey('vip_updates')) return [];

    final raw = box.get('vip_updates');

    if (raw is Map) {
      final cached = Map<String, dynamic>.from(raw);
      final time = DateTime.parse(cached["time"]);
      final diff = DateTime.now().difference(time).inSeconds;

      if (diff < 20) {
        List data = cached["data"];
        return data
            .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }

    return [];
  }

  void _showFullHistory(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FullHistorySheet(historyData: previousGroups),
    );
  }

  void _unlockAndShowHistory() {
    setState(() {
      _isFullHistoryUnlocked = true;
    });
    _showFullHistory(context);
  }

  void _showSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showLoadingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          const Center(child: CircularProgressIndicator(color: Colors.amber)),
    );
  }

  // ✅ REFRESH METHOD - Clears cache and reloads all data
  Future<void> _refreshAllData() async {
    setState(() {
      _isRefreshing = true;
    });

    try {
      // Clear all relevant caches
      final box = Hive.box('fixturesBox');

      // Clear VIP updates cache
      if (box.containsKey('vip_updates')) {
        await box.delete('vip_updates');
        print('🗑 Cleared VIP updates cache');
      }

      // Clear VIP tips cache if exists
      if (box.containsKey('vip_tips')) {
        await box.delete('vip_tips');
        print('🗑 Cleared VIP tips cache');
      }

      // Clear VIP history cache if exists
      if (box.containsKey('vip_history')) {
        await box.delete('vip_history');
        print('🗑 Cleared VIP history cache');
      }

      // Reload all data
      await Future.wait([_loadVip(forceRefresh: true), _loadVipHistory()]);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Data refreshed successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } catch (e) {
      print('Error refreshing data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error refreshing data: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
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
        title: const Text(
          "Premium Picks",
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        // ✅ Add refresh button to app bar
        actions: [
          _isRefreshing
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.amber,
                    ),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.amber),
                  onPressed: _refreshAllData,
                  tooltip: 'Refresh Data',
                ),
        ],
      ),
      body: RefreshIndicator(
        color: Colors.amber,
        onRefresh: _refreshAllData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      "Subscribe to view premium tips ",
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Today's predictions
                if (isLoadingVip)
                  const Center(
                    child: CupertinoActivityIndicator(
                      radius: 15,
                      color: secondary,
                    ),
                  )
                else if (todayPredictions.isEmpty)
                  const Text(
                    "No VIP tips available",
                    style: TextStyle(color: Colors.white54),
                  )
                else
                  ...todayPredictions.map(
                    (pred) => _isSubscribed
                        ? _buildPremiumPredictionCard(pred, isLocked: false)
                        : _buildPremiumPredictionCard(pred, isLocked: true),
                  ),

                const SizedBox(height: 32),

                // Previous Results Section with History Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.history,
                          color: Colors.white54,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "Results",
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _unlockAndShowHistory,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.amber.withOpacity(0.15),
                                  Colors.amber.withOpacity(0.05),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.amber.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  !_isFullHistoryUnlocked
                                      ? Icons.history
                                      : Icons.lock_outline,
                                  size: 12,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isFullHistoryUnlocked
                                      ? "Full History"
                                      : "Watch Ad to see full results",
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber,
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
                const SizedBox(height: 12),

                // History Section
                if (isLoadingHistory)
                  const Center(
                    child: CupertinoActivityIndicator(
                      radius: 15,
                      color: secondary,
                    ),
                  )
                else if (previousGroups.isEmpty)
                  const Center(
                    child: Text(
                      "No history available",
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                else
                  Container(
                    height: 420,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [primary, offbutton],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.08),
                        width: 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.08, 0.92, 1.0],
                        ).createShader(bounds),
                        blendMode: BlendMode.dstIn,
                        child: ListView.builder(
                          key: ValueKey(previousGroups.length),
                          controller: _listScrollController,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: previousGroups.length * 3,
                          itemBuilder: (context, index) {
                            final group = Map<String, dynamic>.from(
                              previousGroups[index % previousGroups.length],
                            );
                            return _buildHistoryGroup(group);
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ... (rest of your existing code: _buildPremiumPredictionCard, _buildHistoryGroup, _parseFixtureString, etc.)
  // Keep all your existing methods unchanged below this line

  Widget _buildPremiumPredictionCard(
    Map<String, dynamic> data, {
    required bool isLocked,
  }) {
    final String statusShort = (data['status'] ?? 'NS')
        .toString()
        .toUpperCase();
    final bool isNotStarted = statusShort == 'NS';
    final bool isFinished =
        statusShort == 'FT' || statusShort == 'AET' || statusShort == 'PEN';
    final bool isLive = !isNotStarted && !isFinished;

    final int? elapsed = int.tryParse(data['elapsed']?.toString() ?? '');
    final int? extra = int.tryParse(data['extra']?.toString() ?? '');

    String liveTimeDisplay = '';
    if (statusShort == 'HT' || statusShort == 'FT') {
      liveTimeDisplay = statusShort;
    } else if (!isNotStarted && elapsed != null) {
      if (extra != null && extra > 0) {
        liveTimeDisplay = "$elapsed+$extra'";
      } else {
        liveTimeDisplay = "$elapsed'";
      }
    }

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

    // Get prediction data if available
    final String prediction = data['prediction'] ?? '';
    final double? confidence = double.tryParse(
      data['confidence']?.toString() ?? '',
    );

    Color homeScoreColor = Colors.white70;
    Color awayScoreColor = Colors.white70;

    if (isFinished && homeScore != null && awayScore != null) {
      if (homeScore > awayScore) {
        homeScoreColor = Colors.greenAccent;
        awayScoreColor = Colors.white70;
      } else if (awayScore > homeScore) {
        awayScoreColor = Colors.greenAccent;
        homeScoreColor = Colors.white70;
      }
    }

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
      statusText = statusShort;
    } else {
      statusColor = Colors.amber;
      statusIcon = Icons.schedule;
      statusText = statusShort;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        if (!isLocked) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PredictionDetails(
                initialData: data,
                fixtureId: data['fixture_id'] as int,
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: const [
                  Icon(Icons.lock, size: 20, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('Subscribe to unlock premium predictions!'),
                  ),
                ],
              ),
              backgroundColor: Colors.amber.shade800,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isLocked
                ? [Colors.grey.shade900, Colors.grey.shade800]
                : [const Color(0xFF1A1A2E), const Color(0xFF16213E)],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: isLocked
                ? Colors.amber.withOpacity(0.15)
                : isLive
                ? Colors.redAccent.withOpacity(0.3)
                : Colors.amber.withOpacity(0.2),
            width: isLive ? 1.5 : 1.0,
          ),
        ),
        child: Stack(
          children: [
            // Live indicator pulse effect
            if (isLive && !isLocked)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'LIVE',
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

            // Premium badge for VIP content
            if (!isLocked && (confidence != null && confidence >= 80))
              Positioned(
                top: 8,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.amber.shade600, Colors.amber.shade800],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.stars, size: 12, color: Colors.white),
                      const SizedBox(width: 4),
                      const Text(
                        'PREMIUM',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(
                children: [
                  // Main match row
                  Row(
                    children: [
                      // Home team
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _teamLogoStyled(homeLogo, size: 52),
                            const SizedBox(height: 12),
                            Text(
                              homeTeam,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: homeScoreColor == Colors.greenAccent
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Score/Time section
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isNotStarted &&
                                homeScore != null &&
                                awayScore != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      "$homeScore",
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                        color: homeScoreColor,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withOpacity(
                                              0.3,
                                            ),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      width: 2,
                                      height: 24,
                                      color: Colors.white.withOpacity(0.2),
                                    ),
                                    Text(
                                      "$awayScore",
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                        color: awayScoreColor,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black.withOpacity(
                                              0.3,
                                            ),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.1),
                                  ),
                                ),
                                child: Text(
                                  matchTime,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),

                            // Status badge
                            if (!isNotStarted) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: statusColor.withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isLive)
                                      AnimatedContainer(
                                        duration: const Duration(seconds: 1),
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
                                    const SizedBox(width: 6),
                                    Text(
                                      statusText,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (liveTimeDisplay.isNotEmpty &&
                                        !isFinished)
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
                      ),

                      // Away team
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _teamLogoStyled(awayLogo, size: 52),
                            const SizedBox(height: 12),
                            Text(
                              awayTeam,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: awayScoreColor == Colors.greenAccent
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Prediction and confidence bar (if available and not locked)
                  if (!isLocked && prediction.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.05),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.amber.shade600,
                                      Colors.orange.shade700,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  prediction.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (confidence != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: confidence / 100,
                                      backgroundColor: Colors.white.withOpacity(
                                        0.1,
                                      ),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            Colors.amber,
                                          ),
                                      minHeight: 4,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  "${confidence.toStringAsFixed(0)}%",
                                  style: const TextStyle(
                                    color: Colors.amber,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Lock overlay for premium content
            if (isLocked)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [primary, primaryGradient],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.amber.shade600,
                                Colors.amber.shade800,
                              ],
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.amber.withOpacity(0.3),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.lock_outline_rounded,
                            size: 24,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'PREMIUM',
                          style: TextStyle(
                            color: Colors.amber.shade400,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Subscribe to unlock predictions',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Subtle gradient overlay for locked cards
            if (isLocked && !isNotStarted)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.3),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryGroup(Map<String, dynamic> group) {
    final rawFixtures = group['fixtures'];

    List<Map<String, dynamic>> fixtures = [];

    if (rawFixtures is List) {
      for (var item in rawFixtures) {
        if (item is Map) {
          fixtures.add(Map<String, dynamic>.from(item));
        } else if (item is String) {
          // Parse the string format
          final parsed = _parseFixtureString(item);
          if (parsed.isNotEmpty) {
            fixtures.add(parsed);
          }
        }
      }
    }

    // print("Parsed fixtures count: ${fixtures.length}");

    if (fixtures.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              group['date']?.toString() ?? '',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white54,
              ),
            ),
          ),
          const SizedBox(height: 12),

          ...fixtures.map<Widget>((match) {
            final String homeTeam = match["home_team"]?.toString() ?? '';
            final String awayTeam = match["away_team"]?.toString() ?? '';
            final String homeLogo = match["home_logo"]?.toString() ?? '';
            final String awayLogo = match["away_logo"]?.toString() ?? '';
            final String prediction = match["prediction"]?.toString() ?? '';
            final String odd = match["odd"]?.toString() ?? '';
            final String status = match["status"]?.toString() ?? 'NS';
            final String homeScore = match["home_score"]?.toString() ?? '-';
            final String awayScore = match["away_score"]?.toString() ?? '-';
            final int? fixtureId = match["fixture_id"];

            String result = "Pending";

            if (status == 'FT') {
              final int? h = int.tryParse(homeScore);
              final int? a = int.tryParse(awayScore);

              if (h != null && a != null) {
                final p = prediction.toUpperCase();

                if (p == "HOME DC" && h >= a) {
                  result = "Won";
                } else if (p == "AWAY DC" && a >= h) {
                  result = "Won";
                } else {
                  result = "Lost";
                }
              }
            }

            // // Debug print
            // print(
            //   "Building card: $homeTeam vs $awayTeam - $homeScore:$awayScore",
            // );

            return _buildFullHistoryCardSlide(context, {
              "home_team": homeTeam,
              "away_team": awayTeam,
              "home_logo": homeLogo,
              "away_logo": awayLogo,
              "tip": prediction,
              "odd": odd,
              "result": result,
              "score": "$homeScore - $awayScore",
              "status": status,
              "home_score": int.tryParse(homeScore),
              "away_score": int.tryParse(awayScore),
              "fixture_id": fixtureId,
            });
          }).toList(),
        ],
      ),
    );
  }

  // Add the parse function at the bottom of your file
  Map<String, dynamic> _parseFixtureString(String str) {
    final Map<String, dynamic> result = {};

    // Pattern to match key=value or key='value'
    final regex = RegExp(r"(\w+)=(?:'([^']*)'|([^,\]\s]+))");

    final matches = regex.allMatches(str);

    for (final match in matches) {
      final key = match.group(1);
      final value = match.group(2) ?? match.group(3);

      if (key != null && value != null) {
        if (value == 'True') {
          result[key] = true;
        } else if (value == 'False') {
          result[key] = false;
        } else if (value == 'None') {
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

  Widget buildVipHistoryCard(BuildContext context, Map<String, dynamic> data) {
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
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
                          // // Tip badge
                          // Text(
                          //   tip,
                          //   style: TextStyle(
                          //     fontSize: 10,
                          //     fontWeight: FontWeight.bold,
                          //     color: secondary,
                          //   ),
                          //   textAlign: TextAlign.center,
                          // ),

                          // const SizedBox(height: 8),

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
}

Widget _teamLogoStyled(String logoUrl, {double size = 48}) {
  if (logoUrl.isEmpty) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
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
        errorBuilder: (context, error, stackTrace) => Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(size / 2),
          ),
          child: Icon(Icons.sports_soccer, size: size - 16, color: Colors.grey),
        ),
      ),
    ),
  );
}

Widget _buildFullHistoryCard(BuildContext context, Map<String, dynamic> match) {
  final homeTeam = match['home_team']?.toString() ?? '';
  final awayTeam = match['away_team']?.toString() ?? '';
  final homeLogo = match['home_logo']?.toString() ?? '';
  final awayLogo = match['away_logo']?.toString() ?? '';
  final tip = match['prediction']?.toString() ?? match['tip']?.toString() ?? '';
  final odd = match['odd']?.toString() ?? '';
  final status = match['status']?.toString() ?? '';

  // Get scores directly from home_score and away_score fields
  final homeScoreDynamic = match['home_score'];
  final awayScoreDynamic = match['away_score'];

  final int? homeScore = homeScoreDynamic != null
      ? int.tryParse(homeScoreDynamic.toString())
      : null;
  final int? awayScore = awayScoreDynamic != null
      ? int.tryParse(awayScoreDynamic.toString())
      : null;

  final String homeScoreStr = homeScore?.toString() ?? '-';
  final String awayScoreStr = awayScore?.toString() ?? '-';

  final bool isDraw =
      homeScore != null && awayScore != null && homeScore == awayScore;
  final bool isHomeWin =
      homeScore != null && awayScore != null && homeScore > awayScore;
  final bool isAwayWin =
      homeScore != null && awayScore != null && awayScore > homeScore;

  // Debug print to see what's coming in
  print(
    "Building card: $homeTeam vs $awayTeam - Score: $homeScoreStr:$awayScoreStr - Tip: $tip - Status: $status",
  );

  // Determine win/loss based on prediction logic
  bool? isWin;
  if (status == 'FT' && homeScore != null && awayScore != null) {
    final String tipUpper = tip.toUpperCase();

    if (tipUpper == 'HOME DC') {
      isWin = homeScore >= awayScore;
    } else if (tipUpper == 'AWAY DC') {
      isWin = awayScore >= homeScore;
    } else if (tipUpper.contains('HOME') ||
        tipUpper.contains('1') ||
        tipUpper.contains('WIN')) {
      isWin = isHomeWin;
    } else if (tipUpper.contains('AWAY') || tipUpper.contains('2')) {
      isWin = isAwayWin;
    } else if (tipUpper.contains('DRAW') || tipUpper.contains('X')) {
      isWin = isDraw;
    } else if (tipUpper.contains('DC') || tipUpper.contains('DOUBLE CHANCE')) {
      if (tipUpper.contains('HOME') || tipUpper.contains('1X')) {
        isWin = isHomeWin || isDraw;
      } else if (tipUpper.contains('AWAY') || tipUpper.contains('X2')) {
        isWin = isAwayWin || isDraw;
      }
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

  return InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PredictionDetails(
            initialData: match,
            fixtureId: match['fixture_id'] as int? ?? 0,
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
                SizedBox(
                  width: 70,
                  child: Column(
                    children: [
                      // // Tip badge
                      // Text(
                      //   tip,
                      //   maxLines: 2,
                      //   overflow: TextOverflow.ellipsis,
                      //   style: TextStyle(
                      //     fontSize: 10,
                      //     fontWeight: FontWeight.bold,
                      //     color: secondary,
                      //   ),
                      //   textAlign: TextAlign.center,
                      // ),
                      const SizedBox(height: 8),

                      // Odd value
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.trending_up,
                            size: 12,
                            color: Colors.white54,
                          ),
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
                        homeScoreStr,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color:
                              status == 'FT' &&
                                  homeScore != null &&
                                  awayScore != null
                              ? (isHomeWin ? secondary : white_100)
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
                        awayScoreStr,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color:
                              status == 'FT' &&
                                  homeScore != null &&
                                  awayScore != null
                              ? (isAwayWin ? secondary : white_100)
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
  );
}

Widget _buildFullHistoryCardSlide(
  BuildContext context,
  Map<String, dynamic> match,
) {
  final homeTeam = match['home_team'] ?? '';
  final awayTeam = match['away_team'] ?? '';
  final homeLogo = match['home_logo'] ?? '';
  final awayLogo = match['away_logo'] ?? '';
  final tip = match['tip'] ?? '';
  final odd = match['odd'] ?? '';
  final score = match['score'] ?? '—';
  final status = match['status'] ?? '';

  // Parse scores
  final List<String> scores = score.split(RegExp(r"[:\-]"));
  final String homeScoreStr = scores.isNotEmpty ? scores[0].trim() : "-";
  final String awayScoreStr = scores.length > 1 ? scores[1].trim() : "-";

  final int? homeScore = int.tryParse(homeScoreStr);
  final int? awayScore = int.tryParse(awayScoreStr);

  final bool isDraw =
      homeScore != null && awayScore != null && homeScore == awayScore;
  final bool isHomeWin =
      homeScore != null && awayScore != null && homeScore > awayScore;
  final bool isAwayWin =
      homeScore != null && awayScore != null && awayScore > homeScore;

  // Determine win/loss based on prediction logic
  bool? isWin;
  if (status == 'FT' && homeScore != null && awayScore != null) {
    final String tipUpper = tip.toUpperCase();

    if (tipUpper == 'HOME DC') {
      isWin = homeScore >= awayScore;
    } else if (tipUpper == 'AWAY DC') {
      isWin = awayScore >= homeScore;
    } else if (tipUpper.contains('HOME') ||
        tipUpper.contains('1') ||
        tipUpper.contains('WIN')) {
      isWin = isHomeWin;
    } else if (tipUpper.contains('AWAY') || tipUpper.contains('2')) {
      isWin = isAwayWin;
    } else if (tipUpper.contains('DRAW') || tipUpper.contains('X')) {
      isWin = isDraw;
    } else if (tipUpper.contains('DC') || tipUpper.contains('DOUBLE CHANCE')) {
      if (tipUpper.contains('HOME') || tipUpper.contains('1X')) {
        isWin = isHomeWin || isDraw;
      } else if (tipUpper.contains('AWAY') || tipUpper.contains('X2')) {
        isWin = isAwayWin || isDraw;
      }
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

  // ✅ Return the actual card widget, not calling another function
  return Container(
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
                    // Tip badge
                    Text(
                      tip,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: secondary,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 8),

                    // Odd value
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.trending_up,
                          size: 12,
                          color: Colors.white54,
                        ),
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
                      homeScoreStr,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color:
                            status == 'FT' &&
                                homeScore != null &&
                                awayScore != null
                            ? (isHomeWin ? secondary : white_100)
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
                      awayScoreStr,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color:
                            status == 'FT' &&
                                homeScore != null &&
                                awayScore != null
                            ? (isAwayWin ? secondary : white_100)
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
  );
}

// Full History Bottom Sheet
class _FullHistorySheet extends StatelessWidget {
  final List<Map<String, dynamic>> historyData;

  const _FullHistorySheet({required this.historyData});

  int getTotalMatches() {
    int total = 0;
    for (var group in historyData) {
      // Try both 'matches' and 'fixtures' keys
      final matches =
          group['matches'] as List<dynamic>? ??
          group['fixtures'] as List<dynamic>?;
      total += matches?.length ?? 0;
    }
    return total;
  }

  String getWinRate() {
    int totalWon = 0;
    int totalMatches = 0;

    for (var group in historyData) {
      final matches =
          group['matches'] as List<dynamic>? ??
          group['fixtures'] as List<dynamic>? ??
          [];
      for (var match in matches) {
        totalMatches++;
        final result = match['result']?.toString().toLowerCase() ?? '';
        if (result == 'won' || result == '✅ won') {
          totalWon++;
        }
      }
    }

    if (totalMatches == 0) return "0%";
    final winRate = (totalWon / totalMatches * 100).round();
    return "$winRate%";
  }

  @override
  Widget build(BuildContext context) {
    final totalMatches = getTotalMatches();
    final winRate = getWinRate();
    final totalGroups = historyData.length;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [offbutton, const Color(0xFF0E1E1A)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 50,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.amber.withOpacity(0.3)),
                  ),
                  child: const Icon(
                    Icons.history,
                    color: Colors.amber,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                const Text(
                  "Premium History",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white54,
                      size: 20,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Stats summary
          // Padding(
          //   padding: const EdgeInsets.symmetric(horizontal: 20),
          //   child: Container(
          //     padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          //     decoration: BoxDecoration(
          //       color: Colors.white.withOpacity(0.03),
          //       borderRadius: BorderRadius.circular(12),
          //       border: Border.all(color: Colors.white.withOpacity(0.08)),
          //     ),
          //     child: Row(
          //       mainAxisAlignment: MainAxisAlignment.spaceBetween,
          //       children: [
          //         _buildStatChip(
          //           "Total Matches",
          //           totalMatches.toString(),
          //           Colors.white54,
          //         ),
          //         _buildStatChip("Win Rate", winRate, Colors.green),
          //         _buildStatChip(
          //           "Groups",
          //           totalGroups.toString(),
          //           Colors.amber,
          //         ),
          //       ],
          //     ),
          //   ),
          // ),

          // const SizedBox(height: 12),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 12),

          // History List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: historyData.length,
              itemBuilder: (context, index) {
                final group = historyData[index];
                // Try both 'matches' and 'fixtures' keys
                final matches =
                    group['matches'] as List<dynamic>? ??
                    group['fixtures'] as List<dynamic>? ??
                    [];

                // Debug print to check data
                print("Group ${group['date']} has ${matches.length} matches");
                if (matches.isNotEmpty) {
                  print("First match: ${matches.first}");
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Date header with match count
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.amber.withOpacity(0.15),
                            Colors.amber.withOpacity(0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.amber.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today,
                            size: 12,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            group['date'] ?? '',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Matches list - Pass directly if _buildFullHistoryCard accepts dynamic
                    ...matches.map((match) {
                      return _buildFullHistoryCard(context, match);
                    }).toList(),

                    const SizedBox(height: 16),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.white54)),
      ],
    );
  }
}
