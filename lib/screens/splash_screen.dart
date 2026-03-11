import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';
// import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/main.dart';
import 'package:onewinner/screens/home.dart';
import 'package:onewinner/subscription_manager.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool showContinue = false;
  bool _isInterstitialAdLoaded = false;
  InterstitialAd? _interstitialAd;
  bool _isSubscribed = false;

  @override
  void initState() {
    super.initState();

    _checkSubscriptionStatus();
    _loadInterstitialAd();

    // Delay for 5 seconds before showing button
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => showContinue = true);
    });
  }

  @override
  void dispose() {
    _interstitialAd?.dispose();
    super.dispose();
  }

  /// CHECK USER SUBSCRIPTION

  void _checkSubscriptionStatus() async {
    var box = Hive.box('userBox');
    bool isSubscribed = box.get('active_subscription', defaultValue: false);
    if (mounted) {
      setState(() {
        _isSubscribed = isSubscribed;
      });
    }
    print(_isSubscribed);
  }

  /// NAVIGATION LOGIC
  void goToApp() {
    if (_isSubscribed) {
      // Skip ads
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const Home()),
      );
    } else {
      //Show interstitial
      _showInterstitialAd();
    }
  }

  //LOAD INTERSTITIAL AD
  void _loadInterstitialAd() {
    print("Loading interstitial ad...");
    InterstitialAd.load(
      adUnitId: adsUnits.IntertistialAd,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          setState(() => _isInterstitialAdLoaded = true);
          debugPrint("Interstitial Ad loaded successfully.");
        },
        onAdFailedToLoad: (LoadAdError error) {
          _isInterstitialAdLoaded = false;
          debugPrint("Interstitial Ad failed to load: $error");
          // Optional: log more details
          debugPrint("Error code: ${error.code}");
          debugPrint("Error domain: ${error.domain}");
          debugPrint("Error message: ${error.message}");
        },
      ),
    );
  }

  void _showInterstitialAd() {
    // First check subscription
    if (SubscriptionManager.subscriptionStatus.value) {
      // User is subscribed → skip ads
      debugPrint("User subscribed, skipping interstitial ad.");
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const Home()),
      );
      return;
    }

    print('Ads called for non-subscribed user');

    if (_isInterstitialAdLoaded && _interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdShowedFullScreenContent: (ad) {
          debugPrint("Interstitial ad showed successfully.");
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          debugPrint("Interstitial failed to show: $error");
          ad.dispose();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const Home()),
          );
        },
        onAdDismissedFullScreenContent: (ad) {
          debugPrint("Interstitial ad dismissed.");
          ad.dispose();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const Home()),
          );
        },
        onAdImpression: (ad) {
          debugPrint("Interstitial ad impression recorded.");
        },
      );

      try {
        _interstitialAd!.show();
        debugPrint("Interstitial ad show called.");
      } catch (e, stack) {
        debugPrint("Error showing interstitial ad: $e");
        debugPrint(stack.toString());
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const Home()),
        );
      } finally {
        _interstitialAd = null;
      }
    } else {
      debugPrint("Interstitial ad not loaded, opening app directly.");
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const Home()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF122E1D), primary],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // LOGO
              Image.asset('assets/images/pro_games.png', width: 140),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/images/pro.png', width: 40, height: 15),
                  const Text(
                    " Betting Tips",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // Show loader only when button is NOT visible
              if (!showContinue)
                const CupertinoActivityIndicator(radius: 15, color: secondary),

              const Spacer(),

              // Show button when showContinue is true
              if (showContinue)
                Padding(
                  padding: const EdgeInsets.only(bottom: 40),
                  child: GestureDetector(
                    onTap: goToApp,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: secondary, width: 1),
                      ),
                      child: const Text(
                        "Continue",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
