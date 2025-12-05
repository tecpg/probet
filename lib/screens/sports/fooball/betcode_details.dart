import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:intl/intl.dart';
import 'package:async/async.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';

class BetcodeDetails extends StatefulWidget {
  final String code;
  final String provider;
  const BetcodeDetails({super.key, required this.code, required this.provider});

  @override
  State<BetcodeDetails> createState() => _ViewPredictionsState();
}

class _ViewPredictionsState extends State<BetcodeDetails> {
  CancelableOperation? _fetchTipsOperation;
  // BannerAd? _bannerAd;
  // bool _isBannerAdLoaded = false;
  bool _isLoading = true;
  bool isDeviceConnected = false;
  bool _isSubscribed = false;
  bool _showFirstImage = true;
  bool isLoading = true;
  bool isLoading_tips = true;
  bool isFavorited = false;
  List<dynamic> tips = [];
  Map<String, dynamic> metaInfo = {};
  String durationText = '';
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  @override
  void initState() {
    super.initState();
    print(widget.provider);
    // _checkSubscriptionStatus();
    _checkConnectivityAndFetchTips();
  }

  // Add this inside your class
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

  Future<void> fetchTips(String betcode, String bookie) async {
    try {
      if (mounted) setState(() => isLoading_tips = true);

      // ✅ Check for internet connection
      bool hasInternet = await InternetConnectionChecker().hasConnection;
      if (!hasInternet) {
        if (mounted) setState(() => isLoading_tips = false);
        _showMessage('No internet connection. Loading cached data...');
        return;
      }

      // ✅ Fetch new data from API
      final result = await ApiService.fetchBetCodePredictions(
        context,
        betcode,
        bookie,
      );

      List<dynamic> picks = result['predictions'] ?? [];
      Map<String, dynamic> meta = result['meta'] ?? [];

      if (mounted) {
        setState(() {
          tips = picks;
          metaInfo = meta;
          isLoading_tips = false;
        });
      }

      if (picks.isEmpty) {
        _showMessage('No picks yet!');
        return;
      }

      // ✅ Extract and parse all item_utc_date
      List<DateTime> dates = picks
          .map<DateTime?>((tip) {
            final dateStr = tip['item_utc_date'];
            return dateStr != null ? DateTime.tryParse(dateStr) : null;
          })
          .whereType<DateTime>() // remove nulls
          .toList();

      final formatter = DateFormat('d MMMM, yyyy'); // e.g., 5 April, 2025
      String durationText = '';

      // After getting earliest and latest:
      if (dates.isNotEmpty) {
        DateTime earliest = dates.reduce((a, b) => a.isBefore(b) ? a : b);
        DateTime latest = dates.reduce((a, b) => a.isAfter(b) ? a : b);

        durationText =
            '${formatter.format(earliest)} - ${formatter.format(latest)}';

        print(durationText); // optional

        // You can store them in state or use them however needed
        if (mounted) {
          setState(() {
            this.durationText =
                durationText; // Store the duration text in state
          });
        }
      }
    } catch (e) {
      _handleError(e);
    }
  }

  void _handleError(dynamic e) {
    _showMessage('Network error');
    if (mounted) setState(() => isLoading = false);
    if (mounted) setState(() => isLoading_tips = false);
  }

  Future<void> _checkConnectivityAndFetchTips() async {
    var betcode = '${widget.code}';
    var bookie = '${widget.provider}';
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchTipsOperation = CancelableOperation.fromFuture(
        fetchTips(betcode, bookie),
      );
    } else {
      _showMessage("No internet connection");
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
        title: Text(
          widget.provider,
          style: TextStyle(color: white, fontSize: 16),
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
        actions: [
          SizedBox(width: 16),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: widget.code));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Code copied to clipboard!',
                    style: TextStyle(color: primary),
                  ),
                  backgroundColor: secondary,
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: secondary,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6.0),
                child: Row(
                  children: [
                    Text(
                      'Copy ${widget.code}',
                      style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(size: 14, Icons.copy_rounded, color: primary),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: 16),
        ],
        backgroundColor: primary_100,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: isLoading_tips
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 15, // Adjust size (default is 10)
                      color: secondary, // Optional: color for iOS 17+
                    ),
                  )
                : tips.isEmpty
                ? const Center(
                    child: Text(
                      "No tips available.",
                      style: TextStyle(color: white, fontSize: 16),
                    ),
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: tips.length,
                    itemBuilder: (context, index) {
                      return betCodeWidget(context, tips[index]);
                    },
                  ),
          ),

          //Banner Ad (if not subscribed)
          if (_isBannerAdLoaded)
            Container(
              color: Colors.transparent,
              height: _bannerAd!.size.height.toDouble(),
              width: _bannerAd!.size.width.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  String timeUntil(DateTime date) {
    final now = DateTime.now();
    final diff = date.difference(now);

    if (diff.isNegative) return 'Already started';

    if (diff.inMinutes < 1) return 'In a few seconds';
    if (diff.inMinutes < 60) return 'In ${diff.inMinutes} min';
    if (diff.inHours < 24) {
      final hours = diff.inHours;
      final minutes = diff.inMinutes % 60;
      return 'In ${hours}h ${minutes}m';
    }
    if (diff.inDays == 1) return 'Tomorrow';
    if (diff.inDays < 7) return 'In ${diff.inDays} days';
    return DateFormat(
      'MMM d, yyyy h:mm a',
    ).format(date); // e.g. Apr 12, 2025 7:00 PM
  }

  Widget betCodeWidget(BuildContext context, dynamic index) {
    var home_team = index['home_team'] ?? 'N/A';
    var away_team = index['away_team'] ?? 'N/A';
    var item_name = index['item_name'] ?? 'N/A';
    var tournament_name = index['tournament_name'] ?? 'N/A';
    var sport_id = index['sport_id'] ?? 'N/A';
    var market_name = index['market_name'] ?? 'N/A';
    var outcome_name = index['outcome_name'] ?? 'N/A';
    var odd_value = index['odd_value'] ?? 'N/A';
    var item_date = index['item_date'] ?? 'N/A';
    var item_utc_date = index['item_utc_date'] ?? 'N/A';

    String timeUntilText = '';
    Color timeColor = Colors.white;
    bool isMatchVeryLate = false;

    if (item_utc_date == null ||
        item_utc_date == '0000-00-00' ||
        item_utc_date.trim().isEmpty) {
      timeUntilText = 'Invalid date';
      timeColor = Color.fromARGB(255, 211, 91, 82);
    } else {
      try {
        // Properly parse as UTC then convert to local
        final matchDateTime = DateTime.parse(item_utc_date).toUtc().toLocal();
        final now = DateTime.now();
        final diff = matchDateTime.difference(now);

        if (diff.isNegative && diff.inMinutes > -10) {
          timeUntilText = 'Already started';
          timeColor = Colors.orange;
        } else if (diff.isNegative &&
            diff.inMinutes <= -10 &&
            diff.inMinutes >= -80) {
          timeColor = Color.fromARGB(255, 247, 88, 77);
        } else if (diff.inMinutes < -80) {
          isMatchVeryLate = true;

          timeColor = Color.fromARGB(255, 247, 88, 77);
        } else if (diff.inMinutes < 60) {
          timeUntilText = 'In ${diff.inMinutes} min';
          timeColor = Colors.white70;
        } else if (diff.inHours < 24) {
          final hours = diff.inHours;
          final minutes = diff.inMinutes % 60;
          timeUntilText = 'In ${hours}h ${minutes}m';
          timeColor = Colors.white70;
        } else if (diff.inDays == 1) {
          timeUntilText = 'Tomorrow';
          timeColor = Colors.white;
        } else if (diff.inDays < 7) {
          timeUntilText = 'In ${diff.inDays} days';
          timeColor = Colors.white70;
        } else {
          timeUntilText = DateFormat(
            'MMM d, yyyy h:mm a',
          ).format(matchDateTime);
          timeColor = Colors.white70;
        }
      } catch (e) {
        timeUntilText = 'Invalid date';
        timeColor = Colors.black;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Container(
        decoration: BoxDecoration(
          color: const Color.fromARGB(179, 11, 37, 56),
          borderRadius: BorderRadius.circular(12),

          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Category Info
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      children: [
                        Text(
                          sport_id,
                          style: TextStyle(color: Colors.white70, fontSize: 10),
                        ),
                        SizedBox(width: 8),
                        Container(
                          height: 16,
                          width: 1,
                          color: Color(0xFF52626E),
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            tournament_name ?? 'Unknown',
                            style: TextStyle(fontSize: 10, color: white),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    timeUntilText,
                    style: TextStyle(color: timeColor, fontSize: 10),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Row 2: Teams
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Prediction Box (market + outcome) using Wrap
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Market Name
                      Container(
                        constraints: BoxConstraints(maxWidth: 150),
                        child: Text(
                          home_team,
                          style: TextStyle(
                            color: white,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          softWrap: true,
                        ),
                      ),

                      Text(
                        'vs',
                        style: TextStyle(
                          color: white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      // Outcome Name
                      Container(
                        constraints: BoxConstraints(maxWidth: 150),
                        child: Text(
                          away_team,
                          style: TextStyle(
                            color: white,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          softWrap: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Row 3: Prediction Details
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Prediction Box (market + outcome) using Wrap
                  Container(
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Market Name
                        Container(
                          constraints: BoxConstraints(maxWidth: 100),
                          child: Text(
                            market_name,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                          ),
                        ),

                        // Divider
                        Container(
                          height: 16,
                          width: 1,
                          color: const Color(0xFF52626E),
                        ),

                        // Outcome Name
                        Container(
                          constraints: BoxConstraints(maxWidth: 150),
                          child: Text(
                            outcome_name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: secondary,
                            ),
                            maxLines: 10,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Spacer
                  const SizedBox(width: 10),

                  // Odd Value (right aligned)
                  Text(
                    odd_value.toString(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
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
}
