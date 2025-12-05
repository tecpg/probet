import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:async/async.dart';
import 'package:onewinner/screens/sports/fooball/betcode_details.dart';

class Betcodes extends StatefulWidget {
  const Betcodes({super.key});

  @override
  State<Betcodes> createState() => _BetcodesState();
}

class _BetcodesState extends State<Betcodes> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  CancelableOperation? _fetchTipsOperation;
  List<dynamic> tips = [];
  String selectedProvider = '1XBet';
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;
  bool _isInterstitialAdLoaded = false;
  InterstitialAd? _interstitialAd;

  final List<String> providers = [
    '1XBet',
    'SportyBet',
    'Paripesa',
    'Betking',
    'Bet9ja',
    '22BET',
    'Betway',
  ];

  @override
  void initState() {
    super.initState();

    _checkConnectivityAndFetchTips('1XBet');
    _loadInterstitialAd();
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

  void _showInterstitialAd(String code, String platform) {
    if (_isInterstitialAdLoaded) {
      _interstitialAd?.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (Ad ad) {
          ad.dispose();
          _loadInterstitialAd(); // Optionally, load another ad
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  BetcodeDetails(code: code, provider: platform),
            ),
          );
        },
        onAdFailedToShowFullScreenContent: (Ad ad, AdError error) {
          ad.dispose();
          _loadInterstitialAd(); // Optionally, load another ad
        },
      );
      _interstitialAd?.show();
      _interstitialAd = null; // Dispose of the ad after showing it
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => BetcodeDetails(code: code, provider: platform),
        ),
      );
    }
  }

  void _handleError(dynamic e) {
    _showMessage('Network error');
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _checkConnectivityAndFetchTips(String provider) async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchTipsOperation = CancelableOperation.fromFuture(fetchTips(provider));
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

  bool _showSuccess = false;

  void _onIconTap() {
    setState(() {
      _showSuccess = true;
    });
  }

  Future<void> fetchTips(String provider) async {
    tips.clear();
    try {
      if (mounted) setState(() => _isLoading = true);

      bool hasInternet = await InternetConnectionChecker().hasConnection;
      if (!hasInternet) {
        if (mounted) setState(() => _isLoading = false);
        _showMessage('No internet connection. Swipe down to refresh');
        return;
      }

      // ✅ Fetch new data from API if there's internet
      List<dynamic> picks = await ApiService.fetchBetCodesByProvider(
        context,
        provider,
      );
      print(picks);

      if (mounted) {
        setState(() {
          tips = picks;
          _isLoading = false;
        });
      }

      if (picks.isEmpty) _showMessage('No picks yet!');
    } catch (e) {
      _showMessage('Error occured. Try again later');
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
        title: const Text(
          "Booking Codes",
          style: TextStyle(
            color: white,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => fetchTips(selectedProvider),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
          child: Column(
            children: [
              // 🔹 Dropdown Button
              Container(
                width: 250,
                decoration: BoxDecoration(
                  border: Border.all(color: primaryGradient),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 2,
                    horizontal: 12,
                  ),
                  child: DropdownButton<String>(
                    isExpanded: true,
                    dropdownColor: primary,
                    value: selectedProvider,
                    underline: const SizedBox(),
                    icon: const Icon(Icons.arrow_drop_down, color: white_100),
                    style: const TextStyle(color: white),
                    items: providers.map((String provider) {
                      return DropdownMenuItem<String>(
                        value: provider,
                        child: Text(
                          provider,
                          style: TextStyle(
                            fontSize: 14,
                            color: const Color.fromARGB(255, 193, 219, 244),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => selectedProvider = value);
                        fetchTips(value);
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 🧾 List of items below
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CupertinoActivityIndicator(
                          radius: 15, // Adjust size (default is 10)
                          color: secondary, // Optional: color for iOS 17+
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8.0),
                        itemCount: tips.length,
                        itemBuilder: (context, index) {
                          return betCodeWidget(context, tips[index]);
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
        ),
      ),
    );
  }

  // 🔹 Custom Widget for Each Bet Code Item
  Widget betCodeWidget(BuildContext context, dynamic data) {
    String odd = data['odd'] ?? '';
    String time = data['post_time'] ?? '';
    String date = data['post_date'] ?? '';
    String code = data['code'] ?? '';
    String platform = data['site'] ?? 'Unknown';
    String timeAgoText = '';
    DateTime? postDateTime;

    if (date != '0000-00-00' && time.isNotEmpty && date.isNotEmpty) {
      try {
        postDateTime = DateTime.parse('$date $time');
        timeAgoText = timeAgo(postDateTime);
      } catch (e) {
        debugPrint('Error parsing date: $e');
      }
    }

    return InkWell(
      onTap: () {
        _showInterstitialAd(code, platform);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [primaryGradient, secondaryGradient],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(1.5),
          child: Container(
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.all(8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(width: 8.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: offbutton,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            child: Text(
                              platform,
                              style: const TextStyle(
                                fontSize: 12,
                                color: white_100,
                              ),
                            ),
                          ),
                          SizedBox(width: 4),
                          Container(
                            decoration: BoxDecoration(
                              color: offbutton,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              timeAgoText,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color.fromARGB(255, 249, 249, 249),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.list, size: 18, color: secondary),
                          const SizedBox(width: 6),
                          Text(
                            code,
                            style: const TextStyle(fontSize: 16, color: white),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.flash_on,
                            size: 16,
                            color: secondary,
                          ),
                          Text(
                            odd,
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color.fromARGB(255, 159, 237, 244),
                            ),
                          ),
                          const Text(
                            ' odds',
                            style: TextStyle(fontSize: 14, color: white_100),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const Icon(Icons.arrow_forward_ios, size: 16, color: white),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
    return '${(diff.inDays / 365).floor()}y ago';
  }
}
