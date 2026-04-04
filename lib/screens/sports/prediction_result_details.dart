import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:onewinner/api/apiConfig.dart';
import 'dart:convert';

import 'package:onewinner/color/colors.dart';

class PredictionResultDetails extends StatefulWidget {
  final Map<String, dynamic> initialData;
  final int fixtureId;

  const PredictionResultDetails({
    super.key,
    required this.initialData,
    required this.fixtureId,
  });

  @override
  State<PredictionResultDetails> createState() =>
      _PredictionResultDetailsState();
}

class _PredictionResultDetailsState extends State<PredictionResultDetails>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _details;
  bool _isLoadingDetails = true;
  String? _error;
  bool _isLoading = false;
  late TabController _tabController;
  List<dynamic> _filterBets(List bets, List<int> ids) {
    return bets.where((b) => ids.contains(b['id'])).toList();
  }

  @override
  void initState() {
    super.initState();

    _fetchFullDetailsInBackground(); // Load richer data silently
    _tabController = TabController(length: 5, vsync: this);
  }

  Future<void> _fetchFixtureDetails({bool forceRefresh = false}) async {
    var box = Hive.box('fixturesDetailsBox');
    final key = widget.fixtureId;

    //1. Try cache first
    if (box.containsKey(key)) {
      final cached = Map<String, dynamic>.from(box.get(key));
      setState(() {
        _details = cached;
        _isLoadingDetails = false;
      });
      return;
    }

    // 2. Fetch from API
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/fixture-details/$key'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await box.put(key, data);

        setState(() {
          _details = data;
          _isLoadingDetails = false;
        });
      } else {
        setState(() {
          _error = 'Failed: ${response.statusCode}';
          _isLoadingDetails = false;
        });
      }
    } catch (e) {
      if (mounted && forceRefresh) {
        setState(() {
          _error = 'Failed to refresh details';
        });
      }
      // Silent fail on background fetch
      debugPrint('Background fetch failed: $e');
    }
  }

  // Pull to refresh
  Future<void> _onRefresh() async {
    setState(() => _isLoading = true);
    await _fetchFixtureDetails(forceRefresh: true);
    setState(() => _isLoading = false);
  }

  // Background fetch (called on init)
  Future<void> _fetchFullDetailsInBackground() async {
    await _fetchFixtureDetails(forceRefresh: false);
  }

  @override
  void dispose() {
    _tabController.dispose();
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
          ],
        ),
        iconTheme: const IconThemeData(color: secondary),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          // ==================== MATCH FIXTURE HEADER ====================
          _matchFixtureHeader(homeTeam, awayTeam, matchTime, fixture),

          // ==================== TABS ====================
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
                Tab(text: "H2H"),
                Tab(text: "Line Up"),
                Tab(text: "Table"),
                Tab(text: "Odds"),
              ],
            ),
          ),

          // ==================== TAB CONTENT ====================
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _matchInfoTab(fixture),
                _h2hTab(_details?['h2h'] as List<dynamic>? ?? []),
                _lineupTab(_details?['lineups'] as List<dynamic>? ?? []),
                _tableTab(table, homeTeam, awayTeam),
                _oddsTab(_details?['odds'] as List<dynamic>? ?? []),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== MATCH FIXTURE HEADER ====================
  Widget _matchFixtureHeader(
    String home,
    String away,
    String time,
    Map fixture,
  ) {
    final status = (fixture['status'] ?? 'NS').toString().toUpperCase();
    final isNotStarted = status == 'NS';

    // Get scores - prioritize widget.initialData, then fallback to fixture
    final homeScore =
        widget.initialData['home_score']?.toString() ??
        fixture['score']?['home']?.toString() ??
        '';

    final awayScore =
        widget.initialData['away_score']
            ?.toString() ?? // ← Fixed: was 'home_score'
        fixture['score']?['away']?.toString() ??
        '';

    final hasScore = homeScore.isNotEmpty && awayScore.isNotEmpty;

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
                widget.initialData['home_logo'] ?? fixture['home_logo'] ?? '',
              ),

              // Center Column
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Show Score if available (highest priority)
                  if (hasScore)
                    Text(
                      "$homeScore - $awayScore",
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: white_100,
                      ),
                    )
                  else if (isNotStarted)
                    // Show Time when not started and no score
                    Text(
                      time,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: white_100,
                      ),
                    ),

                  const SizedBox(height: 4),

                  // Status (only show when match has started)
                  if (!isNotStarted)
                    Text(
                      status,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Colors.greenAccent,
                      ),
                    ),

                  // Show "VS" only when not started AND no score
                  if (isNotStarted && !hasScore)
                    const Text(
                      "VS",
                      style: TextStyle(fontSize: 18, color: secondary),
                    ),
                ],
              ),

              // Away Team
              _teamWidget(
                away,
                widget.initialData['away_logo'] ?? fixture['away_logo'] ?? '',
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _predictionCard(widget.initialData),
          const SizedBox(height: 24),
          _basicInfoCard(fixture),
        ],
      ),
    );
  }

  Widget _basicInfoCard(Map fixture) {
    return Card(
      color: Colors.white.withOpacity(0.07),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _infoRow("Status", fixture['status'] ?? 'NS'),
            const Divider(color: Colors.white24),
            _infoRow("Venue", fixture['venue']?['name'] ?? '—'),
            const Divider(color: Colors.white24),
            _infoRow("Referee", fixture['referee'] ?? '—'),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: white_100)),
          Text(
            value,
            style: const TextStyle(
              color: white_100,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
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
        child: Text(
          "No H2H data available",
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    // Calculate wins safely
    int homeWins = 0;
    int awayWins = 0;
    int draws = 0;

    for (var match in h2h) {
      final homeGoals = match['goals']?['home'];
      final awayGoals = match['goals']?['away'];

      if (homeGoals != null && awayGoals != null) {
        if (homeGoals > awayGoals) {
          homeWins++;
        } else if (awayGoals > homeGoals) {
          awayWins++;
        } else {
          draws++; // ← Add this
        }
      }
    }
    // Safe extraction of first match for summary
    final firstMatch = h2h.isNotEmpty ? h2h.first : null;
    final homeTeam = firstMatch?['teams']?['home'] ?? {};
    final awayTeam = firstMatch?['teams']?['away'] ?? {};

    return Column(
      children: [
        // MATCH LIST
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: h2h.length,
            itemBuilder: (context, index) {
              final match = h2h[index];

              final home = match['teams']?['home'] ?? {};
              final away = match['teams']?['away'] ?? {};
              final homeGoals = match['goals']?['home'];
              final awayGoals = match['goals']?['away'];
              final league = match['league'] ?? {};
              final fixture = match['fixture'] ?? {};

              // Safe date formatting
              String formattedDate = "—";
              if (fixture['date'] != null) {
                try {
                  final dt = DateTime.parse(fixture['date']);
                  formattedDate =
                      "${dt.day.toString().padLeft(2, '0')} "
                      "${_monthName(dt.month)} ${dt.year}";
                } catch (_) {}
              }

              return Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // League + Date
                    Row(
                      children: [
                        if (league['logo'] != null)
                          Image.network(
                            league['logo'],
                            height: 16,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox(height: 16),
                          ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            league['name'] ?? "",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Match Row with safe logos
                    Row(
                      children: [
                        // Home Logo
                        _safeNetworkImage(home['logo'], size: 24),
                        const SizedBox(width: 8),

                        // Home Name
                        Expanded(
                          child: Text(
                            home['name'] ?? 'Home',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: white_100),
                          ),
                        ),

                        // Score
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: offbutton,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            (homeGoals != null && awayGoals != null)
                                ? "$homeGoals - $awayGoals"
                                : "—",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: white,
                            ),
                          ),
                        ),

                        // Away Name
                        Expanded(
                          child: Text(
                            away['name'] ?? 'Away',
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: white_100),
                          ),
                        ),

                        const SizedBox(width: 8),

                        // Away Logo
                        _safeNetworkImage(away['logo'], size: 24),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        // Win Summary

        // 🔥 WIN SUMMARY (Home - Draws - Away)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 40),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            decoration: BoxDecoration(
              color: primary,
              border: Border(
                top: BorderSide(color: secondary.withOpacity(0.3)),
              ),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Home Wins
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _safeNetworkImage(homeTeam['logo'], size: 32),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "$homeWins",
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.greenAccent,
                            ),
                          ),
                          const Text(
                            "Wins",
                            style: TextStyle(fontSize: 12, color: white_100),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Draws
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        "$draws",
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: white_100,
                        ),
                      ),
                      const Text(
                        "Draws",
                        style: TextStyle(fontSize: 12, color: white_100),
                      ),
                    ],
                  ),
                ),

                // Away Wins
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "$awayWins",
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.orangeAccent,
                            ),
                          ),
                          const Text(
                            "Wins",
                            style: TextStyle(fontSize: 12, color: white_100),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      _safeNetworkImage(awayTeam['logo'], size: 32),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
        child: Text("No odds available", style: TextStyle(color: Colors.grey)),
      );
    }

    return DefaultTabController(
      length: 6,
      child: Column(
        children: [
          TabBar(
            isScrollable: true,
            dividerColor: offbutton,
            unselectedLabelColor: white_100,
            labelColor: secondary,
            indicatorColor: secondary,
            tabs: const [
              Tab(text: "Overview"),
              Tab(text: "Goals"),
              Tab(text: "HT/FT"),
              Tab(text: "BTS"),
              Tab(text: "Handicap"),
              Tab(text: "Correct Score"),
            ],
          ),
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
                      width: 12,
                      height: 12,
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

  Widget _predictionCard(Map<String, dynamic> data) {
    return Card(
      color: Colors.white.withOpacity(0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Our Prediction",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: white_100,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              data['prediction'] ?? "No prediction",
              style: const TextStyle(
                fontSize: 22,
                color: secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Odd: ${data['odd'] ?? '-'}",
              style: const TextStyle(fontSize: 17, color: white_100),
            ),
          ],
        ),
      ),
    );
  }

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

  Widget _buildOddsList(List bets) {
    if (bets.isEmpty) {
      return const Center(
        child: Text("No data", style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: bets.length,
      itemBuilder: (context, index) {
        final bet = bets[index];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 🔥 TITLE
            Text(
              bet['name'] ?? '',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: white_100,
              ),
            ),

            const SizedBox(height: 8),

            // 🔥 VALUES CONTAINER
            _buildValues(bet['values'] ?? []),

            const SizedBox(height: 16),
          ],
        );
      },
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
                colors: [primaryGradient, Color(0xFF122E1D)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [_teamInfo(home, homeLogo)],
                ),
                _pitchTeam(home, true),

                const SizedBox(height: 20),
                const Divider(color: Color.fromARGB(255, 143, 140, 140)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [_teamInfo(away, awayLogo)],
                ),
                const SizedBox(height: 20),

                _pitchTeam(away, false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _teamInfo(dynamic team, String logoUrl) {
    // Safe extraction with fallbacks
    final String coachName =
        (team is Map ? team['coach']?.toString() : null) ?? '-';
    final String formation =
        (team is Map ? team['formation']?.toString() : null) ?? '-';

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Team Logo with robust error & loading handling
            if (logoUrl.isNotEmpty)
              Image.network(
                logoUrl,
                height: 28,
                width: 28,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.shield_outlined,
                    size: 28,
                    color: Colors.grey,
                  );
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const SizedBox(
                    height: 12,
                    width: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: white_100,
                    ),
                  );
                },
              )
            else
              const Icon(Icons.shield_outlined, size: 28, color: Colors.grey),

            const SizedBox(height: 4),

            // Coach
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Coach: ",
                  style: TextStyle(fontSize: 12, color: white),
                ),
                Flexible(
                  child: Text(
                    coachName,
                    style: const TextStyle(
                      fontSize: 13,
                      color: white,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 2),

            // Formation
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Formation: ",
                  style: TextStyle(fontSize: 12, color: white),
                ),
                Flexible(
                  child: Text(
                    formation,
                    style: const TextStyle(
                      fontSize: 14,
                      color: white,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pitchTeam(dynamic team, bool isHome) {
    final players = team['players'] ?? [];
    final formation = team['formation'] ?? "";

    final lines = splitPlayersByFormation(players, formation);

    // ✅ Flip vertically (formation order)
    final displayLines = isHome ? lines : lines.reversed.toList();

    return Column(
      children: displayLines.map<Widget>((line) {
        // ✅ Optional: flip horizontally for away team
        final displayLine = isHome ? line : line.reversed.toList();

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: displayLine.map<Widget>((player) {
              return Expanded(
                child: Column(
                  children: [
                    // 🔵 ICON (normal, NOT rotated)
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.green.shade700,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 4),

                    // 🔤 NAME (normal, NOT rotated)
                    Text(
                      player,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10, color: Colors.white),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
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
}

// Reusable safe image widget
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
