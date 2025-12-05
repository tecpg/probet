import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;

import 'package:intl/intl.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/rewardedAdManager.dart';
import 'package:onewinner/screens/sports/fooball/daily2odd_details.dart';

class Daily2odds extends StatefulWidget {
  const Daily2odds({Key? key}) : super(key: key);

  @override
  State<Daily2odds> createState() => _Daily2oddsState();
}

class _Daily2oddsState extends State<Daily2odds> {
  List<dynamic> predictions = [];
  bool isLoading = true;
  String errorMessage = '';
  final RewardedAdManager adManager = RewardedAdManager();
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  @override
  void initState() {
    super.initState();
    fetchPredictions();

    adManager.loadAd(); // Preload ad on screen open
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

  Future<void> fetchPredictions() async {
    try {
      final response = await http.get(
        Uri.parse(
          "https://www.bettingtipsnet.com/ios/bookings/get_top_tips.php",
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        setState(() {
          predictions = data; // data is already a list of groups
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = 'Failed to load data (${response.statusCode})';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  double calculateSumOdds(List<dynamic> games) {
    double sum = 0.0;
    for (var game in games) {
      final odd = double.tryParse(game['odd'].toString()) ?? 0.0;
      sum += odd;
    }
    return sum;
  }

  /// ✅ Calculate result summary
  String calculateResultSummary(List<dynamic> games) {
    int wonCount = games
        .where((g) => g['result']?.toString().toUpperCase() == 'WON')
        .length;
    return "$wonCount/${games.length}";
  }

  Widget buildGameList(List<dynamic> games, String date) {
    // 🔹 Check if the prediction date is today
    final DateTime predictionDate = DateFormat('dd-MM-yyyy').parse(date);
    final DateTime today = DateTime.now();
    final bool isToday =
        predictionDate.year == today.year &&
        predictionDate.month == today.month &&
        predictionDate.day == today.day;

    // 🔹 If today, show ONLY the Subscribe button
    if (isToday) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              Icon(Icons.workspace_premium, color: secondary),
              Text('Tap to Unlock', style: TextStyle(color: white)),
            ],
          ),
        ),
      );
    }

    // 🔹 Otherwise, show the games list
    return Column(
      children: games.map((game) {
        final result = game['result']?.toString().toUpperCase();
        final isWon = result == 'WON';
        final isLost = result == 'LOST';

        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            isWon
                ? Icons.check
                : isLost
                ? Icons.close
                : Icons.help_outline, // Pending/unknown
            color: isWon
                ? Colors.green
                : isLost
                ? const Color.fromARGB(255, 252, 82, 107)
                : Colors.grey,
          ),
          title: Text(
            game['fixtures'],
            style: const TextStyle(fontWeight: FontWeight.w600, color: white),
          ),
          trailing: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Text(
              get70Percent(game['odd']),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isWon
                    ? Colors.green.shade700
                    : isLost
                    ? const Color.fromARGB(255, 252, 82, 107)
                    : Colors.grey,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Daily2odds', style: TextStyle(color: white, fontSize: 16)),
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
          // Main list should expand to fill space above banner
          Expanded(
            child: isLoading
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 15, // Adjust size (default is 10)
                      color: secondary, // Optional: color for iOS 17+
                    ),
                  )
                : errorMessage.isNotEmpty
                ? Center(child: Text(errorMessage))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: predictions.length,
                    itemBuilder: (context, index) {
                      final group = predictions[index];
                      final games = group['games'] as List<dynamic>;
                      final double sumOdds = calculateSumOdds(games);
                      final String resultSummary = calculateResultSummary(
                        games,
                      );

                      final DateTime predictionDate = DateFormat(
                        'dd-MM-yyyy',
                      ).parse(group['date']);
                      final DateTime today = DateTime.now();

                      final bool isToday =
                          predictionDate.year == today.year &&
                          predictionDate.month == today.month &&
                          predictionDate.day == today.day;

                      final Color displayColor = resultSummary == "2/2"
                          ? Colors.green
                          : resultSummary == "1/1"
                          ? Colors.green
                          : resultSummary == "1/2"
                          ? Colors.orange
                          : Colors.red;

                      return InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          // _handleLockedItemTap(context, group);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => Daily2oddDetails(
                                games: games,
                                date: group['date'],
                                totalOdds: sumOdds,
                                resultSummary: resultSummary,
                              ),
                            ),
                          );
                        },
                        child: Card(
                          color: primary,
                          margin: const EdgeInsets.only(bottom: 15),
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: const BorderSide(
                              color: Color.fromARGB(255, 30, 48, 62),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 🔹 Date, Total Odds, Result
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_month_outlined,
                                          size: 18,
                                          color: secondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          formatDate(group['date']),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color.fromARGB(
                                              255,
                                              128,
                                              130,
                                              128,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        if (!isToday)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 6,
                                                  ),

                                              child: Text(
                                                resultSummary,
                                                style: TextStyle(
                                                  color: displayColor,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                const Divider(
                                  color: Color.fromARGB(255, 37, 67, 92),
                                  thickness: .5,
                                ),
                                buildGameList(games, group['date']),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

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

  void _handleLockedItemTap(BuildContext context, dynamic group) {
    final games = group['games'] as List<dynamic>;
    final double sumOdds = calculateSumOdds(games);
    final String resultSummary = calculateResultSummary(games);

    if (adManager.isAdReady) {
      adManager.showAd(
        () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => Daily2oddDetails(
              games: games,
              date: group['date'],
              totalOdds: sumOdds,
              resultSummary: resultSummary,
            ),
          ),
        ),
        () => _showSnackbar(
          context,
          'No ad available right now. Please try again later.',
        ),
      );
    } else {
      _showLoadingDialog(context);
      adManager.loadAdWithCallback((success) {
        Navigator.pop(context); // Close loading dialog
        if (success) {
          adManager.showAd(
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => Daily2oddDetails(
                  games: games,
                  date: group['date'],
                  totalOdds: sumOdds,
                  resultSummary: resultSummary,
                ),
              ),
            ),
            () =>
                _showSnackbar(context, 'Ad failed to show. Please try again.'),
          );
        } else {
          _showSnackbar(context, 'No ad available. Try again later.');
        }
      });
    }
  }

  void _showSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: secondary,
        content: Text(
          message,
          style: TextStyle(fontSize: 16, color: primary_100),
        ),
      ),
    );
  }

  void _showLoadingDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: const CupertinoActivityIndicator(radius: 15, color: secondary),
      ),
    );
  }
}

class Daily2oddsDetails {}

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
    return DateFormat("d MMM yyyy").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}

String get70Percent(String odd) {
  final value = double.tryParse(odd);
  return value != null ? (value * 0.7).toStringAsFixed(2) : '0.00';
}
