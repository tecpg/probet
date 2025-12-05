import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:intl/intl.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/country_code.dart' as CountryData;
import 'package:onewinner/screens/market_prediction_dart.dart';
import 'package:onewinner/screens/sports/basketball/bb_predictions.dart'
    hide formatDate;
import 'package:onewinner/screens/sports/fooball/market_tips.dart';

class Daily2oddDetails extends StatefulWidget {
  final List<dynamic> games;
  final String date;
  final double totalOdds;
  final String resultSummary;

  const Daily2oddDetails({
    super.key,
    required this.games,
    required this.date,
    required this.totalOdds,
    required this.resultSummary,
  });

  @override
  State<Daily2oddDetails> createState() => _Daily2oddDetailsState();
}

class _Daily2oddDetailsState extends State<Daily2oddDetails> {
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;
  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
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

  // 🔹 Helper: Choose background color for the score
  Color getScoreBackgroundColor(String score) {
    if (score.toLowerCase() == 'won' || score == '2/2') {
      return Colors.green.shade600; // ✅ Winning
    } else if (score.toLowerCase() == 'lost' || score == '0/2') {
      return Colors.red.shade600; // ❌ Losing
    } else if (score.toLowerCase() == 'won' || score == '1/1') {
      return Colors.green.shade600; // ✅ Winning
    } else if (score.toLowerCase() == 'pending') {
      return Colors.orange.shade600; // ⏳ Pending
    }
    return Colors.blueGrey.shade400; // Default / unknown
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Prepare the date check at the top of build

    final DateTime predictionDate = DateFormat('dd-MM-yyyy').parse(widget.date);
    final DateTime today = DateTime.now();

    final bool isToday =
        predictionDate.year == today.year &&
        predictionDate.month == today.month &&
        predictionDate.day == today.day;

    final String displayResult = isToday ? "Not yet" : widget.resultSummary;

    final Color displayColor = isToday
        ? Colors.blueGrey
        : widget.resultSummary == "2/2"
        ? Colors.green
        : widget.resultSummary == "1/1"
        ? Colors.green
        : widget.resultSummary == "1/2"
        ? Colors.orange
        : Colors.red;

    return Scaffold(
      backgroundColor: primary,
      appBar: AppBar(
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
        title: Text(
          formatDate2(widget.date),
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        backgroundColor: primary,
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // 🔹 Total Odds + Result
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // 🔹 Show Result ONLY if not today
              if (!isToday)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: displayColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "Result: $displayResult",
                    style: TextStyle(fontSize: 14, color: white_100),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 8),

          // 🔹 Games list
          ...widget.games.map((game) {
            return isToday
                ? getMarketTips(
                    context,
                    game,
                    'football.png',
                  ) // ✅ Show Subscribe button for today
                : getMarketTipResults(
                    context,
                    game,
                    'football.png',
                  ); // ✅ Show results for other days
          }).toList(),

          const SizedBox(height: 24),
          // Banner at bottom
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

  String tip = PredictionData.getPredictionValue(tipDescription);

  String homeTeam = teams[0].trim();
  String awayTeam = teams.length > 1 ? teams[1].replaceAll(".", "").trim() : '';

  String flagString = flag;

  List<String> parts = flagString.split(' - ');

  var country = league.split(':').first.trim();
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
                                        tip,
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
                                  get70Percent(odd),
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

  var country = league.split(':').first.trim();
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
                                        get70Percent(odd),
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

String get70Percent(String odd) {
  final value = double.tryParse(odd);
  return value != null ? (value * 0.7).toStringAsFixed(2) : '0.00';
}

String formatDate(String rawDate) {
  try {
    final parsedDate = DateFormat("dd-MM-yyyy").parse(rawDate);
    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (parsedDate == today) {
      return "Today";
    } else if (parsedDate == yesterday) {
      return "Yesterday";
    }

    // Otherwise format as: 5 Oct 2025
    return DateFormat("d MMM").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}

String formatDate2(String rawDate) {
  try {
    final parsedDate = DateFormat("dd-MM-yyyy").parse(rawDate);
    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (parsedDate == today) {
      return "Today";
    } else if (parsedDate == yesterday) {
      return "Yesterday";
    }

    // Otherwise format as: 5 Oct 2025
    return DateFormat("d MMM yyyy").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}
