import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/main.dart';
import 'package:onewinner/screens/home.dart';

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
    // bool subscribed = box.get('active_subscription', defaultValue: false);

    //if (mounted) setState(() => _isSubscribed = subscribed);
  }

  /// NAVIGATION LOGIC
  void goToApp() {
    if (_isSubscribed) {
      // Skip ads
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MyApp()),
      );
    } else {
      // Show interstitial
      _showInterstitialAd();
    }
  }

  /// LOAD INTERSTITIAL AD
  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: adsUnits.IntertistialAd,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          setState(() => _isInterstitialAdLoaded = true);
        },
        onAdFailedToLoad: (error) {
          _isInterstitialAdLoaded = false;
        },
      ),
    );
  }

  /// SHOW AD OR OPEN APP
  void _showInterstitialAd() {
    if (_isInterstitialAdLoaded && _interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          ad.dispose();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => Home()),
          );
        },
      );

      _interstitialAd!.show();
      _interstitialAd = null;
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => Home()),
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

              const CupertinoActivityIndicator(radius: 15, color: secondary),

              const Spacer(),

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
