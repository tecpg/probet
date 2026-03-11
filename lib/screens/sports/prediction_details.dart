import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';

class PredictionDetails extends StatelessWidget {
  final Map<String, dynamic> data;
  final String sport;

  const PredictionDetails({super.key, required this.data, required this.sport});

  @override
  Widget build(BuildContext context) {
    // Extract data (unchanged)
    final league = data['league'] ?? '';
    final fixture = data['fixtures'] ?? '';
    final time = data['match_time'].toString().replaceAll('GMT', '').trim();
    final date = data['date'] ?? '';
    final homeLogo = data['home_flag'] ?? '';
    final awayLogo = data['away_flag'] ?? '';
    final teams = fixture.split(RegExp(r' vs | VS | Vs '));
    final homeTeam = teams.isNotEmpty ? teams[0].trim() : '-';
    final awayTeam = teams.length > 1
        ? teams[1].replaceAll('.', '').trim()
        : '-';

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: primary,
        appBar: AppBar(
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF122E1D), primary],
              ),
            ),
          ),
          title: Text(league, style: TextStyle(color: white_100, fontSize: 14)),
          iconTheme: const IconThemeData(color: secondary),
          backgroundColor: primary,
          elevation: 0,
        ),
        body: Column(
          children: [
            // 1. Match Fixture Card – at the very top
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: _matchFixtureCard(
                league: league,
                homeTeam: homeTeam,
                awayTeam: awayTeam,
                homeLogo: homeLogo,
                awayLogo: awayLogo,
                time: time,
                date: date,
              ),
            ),

            // 2. TabBar – directly below the fixture card
            Container(
              color: primary, // match background
              child: const TabBar(
                indicatorColor: secondary,
                labelColor: white_100,
                dividerColor: primary,
                unselectedLabelColor: Color.fromARGB(255, 174, 174, 174),
                labelStyle: TextStyle(fontWeight: FontWeight.w600),
                tabs: [
                  Tab(text: 'Prediction'),
                  Tab(text: 'Match Info'),
                  Tab(text: 'Line-up'),
                  Tab(text: 'H2H'),
                ],
              ),
            ),

            // 3. Tab content – fills the rest of the screen
            Expanded(
              child: TabBarView(
                children: [
                  _predictionTab(),
                  _matchInfoTab(),
                  _lineupTab(),
                  _h2hTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────
  // Match Fixture Card (unchanged or lightly improved)
  // ────────────────────────────────────────────────
  Widget _matchFixtureCard({
    required String league,
    required String homeTeam,
    required String awayTeam,
    required String homeLogo,
    required String awayLogo,
    required String time,
    required String date,
  }) {
    return Card(
      color: const Color.fromARGB(14, 100, 180, 246).withOpacity(0.08),
      elevation: .5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: _teamSide(homeLogo, homeTeam)),
            _vsTimeDate(league, time, date),
            Expanded(child: _teamSide(awayLogo, awayTeam, isRight: true)),
          ],
        ),
      ),
    );
  }

  Widget _teamSide(String logo, String name, {bool isRight = false}) {
    return Column(
      children: [
        _teamLogo(logo),
        const SizedBox(height: 8),
        Text(
          name,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: white_100,
            fontSize: 13,
            fontWeight: isRight ? FontWeight.w600 : FontWeight.w500,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _vsTimeDate(String league, String time, String date) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          time,
          style: const TextStyle(
            color: white_100,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),

        Text(
          date,
          style: TextStyle(color: white_100.withOpacity(0.8), fontSize: 12),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  // Your existing tab & helper widgets remain the same
  // (just showing placeholders for brevity)
  Widget _predictionTab() => const Center(
    child: Text('Prediction content', style: TextStyle(color: white_100)),
  );
  Widget _matchInfoTab() =>
      ListView(padding: const EdgeInsets.all(16), children: [/* your rows */]);
  Widget _lineupTab() => const Center(
    child: Text('Line-ups', style: TextStyle(color: white_100)),
  );
  Widget _h2hTab() => const Center(
    child: Text('H2H', style: TextStyle(color: white_100)),
  );

  Widget _teamLogo(String url) {
    if (url.isEmpty)
      return const Icon(Icons.shield, color: white_100, size: 48);
    return Image.network(
      url,
      width: 48,
      height: 48,
      errorBuilder: (_, __, ___) =>
          const Icon(Icons.shield, color: white_100, size: 48),
    );
  }
}
