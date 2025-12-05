import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:onewinner/color/colors.dart';

class MatchDetailsScreen extends StatelessWidget {
  final Map<String, String> match;

  const MatchDetailsScreen({Key? key, required this.match}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final fixture = match['fixture'] ?? 'Unknown Match';
    final competition = match['competition'] ?? 'Unknown League';
    final odd = match['odds'] ?? 'N/A';
    final prediction = match['prediction'] ?? 'N/A';
    final dateTime = match['date_time'] ?? 'N/A';

    final homeFlag = match['team1_flag'] ?? '';
    final awayFlag = match['team2_flag'] ?? '';

    final team1RateStr = match['team1_rate'] ?? '0.0';
    final team2RateStr = match['team2_rate'] ?? '0.0';

    final team1Review = match['team1_info'] ?? '0.0';
    final team2Review = match['team2_info'] ?? '0.0';

    final double team1Rate = double.tryParse(team1RateStr) ?? 0.0;
    final double team2Rate = double.tryParse(team2RateStr) ?? 0.0;

    // Determine which rate is lower
    final bool isTeam1Lower = team1Rate < team2Rate;
    final bool isEqual = team1Rate == team2Rate;

    final teams = fixture.split(' vs ');
    final homeTeam = teams.isNotEmpty ? teams[0].trim() : 'Home';
    final awayTeam = teams.length > 1 ? teams[1].trim() : 'Away';

    final parts = dateTime.split(',');
    final matchDate = parts.isNotEmpty ? parts[0].trim() : '';
    final matchTime = parts.length > 1 ? parts[1].trim() : '';

    final tips = match['tips'] ?? 'No detailed tips available.';

    // Convert to double
    final double oddDouble = double.tryParse(odd) ?? 0.0;

    final String flag = getPredictionFlag(
      finalPrediction: prediction,
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      homeFlag: homeFlag,
      awayFlag: awayFlag,
    );

    String predictionText = generateMatchReview(
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      teamRate1: team1Rate,
      teamRate2: team2Rate,
      predictionOdd: oddDouble,
      finalPredictionTeam: prediction,
    );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false, // disable default back button
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF122E1D), // Start color
                primary, // End color
              ],
            ),
          ),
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
        // Custom back button
        title: Flexible(
          child: Text(
            '$homeTeam vs $awayTeam',
            style: const TextStyle(color: Colors.white, fontSize: 16),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ),

      backgroundColor: primary,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🏆 Competition & Date/Time
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  competition,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            /// 🥅 Teams & Flags
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                /// Home
                Column(
                  children: [
                    Image.network(
                      homeFlag,
                      width: 50,
                      height: 50,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.flag,
                        size: 48,
                        color: Colors.white30,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 80, // Adjust width based on your layout needs
                      child: Text(
                        homeTeam,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,

                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    /// VS text
                    const Text(
                      'VS',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      matchDate,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white54,
                      ),
                    ),
                    Text(
                      matchTime,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),

                /// Away
                Column(
                  children: [
                    Image.network(
                      awayFlag,
                      width: 50,
                      height: 50,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.flag,
                        size: 48,
                        color: Colors.white30,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 80, // Adjust width based on your layout needs
                      child: Text(
                        awayTeam,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,

                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 30),

            /// 📊 Prediction / Odds
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    team1RateStr,
                    style: TextStyle(
                      color: isEqual
                          ? Colors
                                .white // Same rate
                          : isTeam1Lower
                          ? Colors
                                .red // Lower rate
                          : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    odd,
                    style: const TextStyle(
                      color: secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: offbutton,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    team2RateStr,
                    style: TextStyle(
                      color: isEqual
                          ? Colors.white
                          : !isTeam1Lower
                          ? Colors.red
                          : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            /// 📌 Tips / Analysis
            const Text(
              'Tips & Analysis',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),

            teamTipsCard(
              teamName: homeTeam,
              teamLogoUrl: homeFlag,
              tipsText: team1Review,
              rate: team1RateStr,
            ),
            teamTipsCard(
              teamName: awayTeam,
              teamLogoUrl: awayFlag,
              tipsText: team2Review,
              rate: team2RateStr,
            ),
            const SizedBox(height: 12),
            const Text(
              'Final Prediction',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            predictionCard(
              teamName: prediction,
              teamLogoUrl: flag,
              prediction: predictionText, // show stronger team’s rate,
              rate: odd,
            ),
          ],
        ),
      ),
    );
  }
}

Widget teamTipsCard({
  required String teamName,
  required String teamLogoUrl,
  required String tipsText,
  required String rate,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: const LinearGradient(
        colors: [
          Color.fromARGB(171, 7, 20, 29),
          Color.fromARGB(255, 11, 26, 36),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// Row: Logo + Team Name + Rate
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  /// Team Logo
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(
                      teamLogoUrl,
                      width: 30,
                      height: 30,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.sports_soccer,
                        size: 30,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  /// Team Name
                  Text(
                    teamName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              /// Rate
              Text(
                rate,
                style: const TextStyle(
                  color: white_100,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          /// Tips Analysis Text
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Text(
              tipsText,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget predictionCard({
  required String teamName,
  required String teamLogoUrl,
  required String prediction,
  required String rate,
}) {
  return Container(
    padding: const EdgeInsets.all(12),
    margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: const LinearGradient(
        colors: [
          Color.fromARGB(255, 5, 56, 96),
          Color.fromARGB(255, 52, 104, 3),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// Row: Logo + Team Name + Rate
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  /// Team Logo
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(
                      teamLogoUrl,
                      width: 30,
                      height: 30,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.sports_soccer,
                        size: 30,
                        color: secondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  /// Team Name
                  Text(
                    teamName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              /// Rate
              Text(
                rate,
                style: const TextStyle(
                  color: white_100,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          /// Tips Analysis Text
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Text(
              prediction,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}

String generateMatchReview({
  required String homeTeam,
  required String awayTeam,
  required double teamRate1, // rating for home team
  required double teamRate2, // rating for away team
  required double predictionOdd, // e.g., 2.30
  required String finalPredictionTeam, // predicted team to win OR "Draw"
}) {
  // Calculate the rating difference
  final double difference = (teamRate1 - teamRate2).abs();

  // Threshold for wide vs slim gap
  const double wideGapThreshold = 0.8;

  // Determine opponent based on final prediction team
  final String opponentTeam = finalPredictionTeam == homeTeam
      ? awayTeam
      : homeTeam;

  // 👉 Case 1: Final prediction is Draw
  if (finalPredictionTeam.toLowerCase() == 'draw') {
    if (difference >= wideGapThreshold) {
      // If there’s a clear stronger team, suggest safer Win/Draw
      final String strongerTeam = teamRate1 > teamRate2 ? homeTeam : awayTeam;
      return "The final prediction was a Draw, but the rating gap is "
          "${difference.toStringAsFixed(2)} indicating $strongerTeam is stronger.\n"
          "⚖️ Safer Pick: $strongerTeam or Draw (Double Chance)";
    } else {
      // Ratings are close → keep Draw
      return "The final prediction is Draw, and the rating gap is only "
          "${difference.toStringAsFixed(2)} showing both teams are evenly matched.\n"
          "✅ Final Pick: Draw";
    }
  }

  // 👉 Case 2: Final prediction is a team to win
  if (difference >= wideGapThreshold) {
    // Wide gap → confident straight win
    return "The rating gap is ${difference.toStringAsFixed(2)}, showing a strong advantage "
        "for $finalPredictionTeam over $opponentTeam.\n"
        "✅ Final Pick: $finalPredictionTeam";
  } else {
    // Slim gap → normally go safer, but check the odd
    if (predictionOdd < 2.00) {
      // Keep original win pick because the odd is already low
      return "The rating gap is ${difference.toStringAsFixed(2)}, indicating a closer contest. "
          "⚠️ Normally we’d go safer with Win/Draw, but since the odd "
          "(${predictionOdd.toStringAsFixed(2)}) is already below 2.00, "
          "a double chance would drop the value further.\n"
          "✅ Final Pick: $finalPredictionTeam";
    } else {
      // Use safer double chance because odd is high enough
      return "The rating gap is only ${difference.toStringAsFixed(2)}, so this could be tight.\n"
          "⚖️ Safer Pick: $finalPredictionTeam or Draw (Double Chance)";
    }
  }
}

String getPredictionFlag({
  required String finalPrediction, // e.g. "kfum to win" or "Draw"
  required String homeTeam,
  required String awayTeam,
  required String homeFlag, // e.g. 🇳🇴
  required String awayFlag, // e.g. 🇳🇴
}) {
  final lowerPrediction = finalPrediction.toLowerCase().trim();
  final lowerHomeTeam = homeTeam.toLowerCase().trim();
  final lowerAwayTeam = awayTeam.toLowerCase().trim();

  // Get key parts (like the first word of each team)
  final homeKey = lowerHomeTeam.split(' ').first; // "kfum"
  final awayKey = lowerAwayTeam.split(' ').first; // "fredrikstad"

  print('homeKey: $homeKey');
  print('awayKey: $awayKey');
  print('prediction: $lowerPrediction');

  // Match by full team name first
  if (lowerPrediction.contains(lowerHomeTeam)) {
    return homeFlag;
  }
  if (lowerPrediction.contains(lowerAwayTeam)) {
    return awayFlag;
  }

  // Match by the keyword (first word)
  if (lowerPrediction.contains(homeKey)) {
    return homeFlag;
  }
  if (lowerPrediction.contains(awayKey)) {
    return awayFlag;
  }

  // For Draw or no match
  return '';
}
