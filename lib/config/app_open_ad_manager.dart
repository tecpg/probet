
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;

class AppOpenAdManager {
  AppOpenAd? _appOpenAd;
  bool _isShowingAd = false;
  bool _isSubscribed = false;
  DateTime? _adLoadedTime;

  // Ad validity duration
  final Duration maxCacheDuration = Duration(hours: 4);

  AppOpenAdManager() {
    loadAd();
  }

  void loadAd() {
    if (_isSubscribed) return; // No ads for subscribed users

    AppOpenAd.load(
      adUnitId: adsUnits.AppOpenAd,
      request: AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenAd = ad;
          _adLoadedTime = DateTime.now();
          print('App Open Ad loaded');
        },
        onAdFailedToLoad: (error) {
          print('App Open Ad failed to load: $error');
          _appOpenAd = null;
        },
      ),
    );
  }

  bool isAdAvailable() {
    return _appOpenAd != null &&
        _adLoadedTime != null &&
        DateTime.now().difference(_adLoadedTime!) < maxCacheDuration;
  }

  void showAdIfAvailable() {
    if (!isAdAvailable()) {
      print('Ad not available or expired.');
      loadAd();
      return;
    }

    if (_isShowingAd) {
      print('Ad is already being shown.');
      return;
    }

    _appOpenAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        print('App Open Ad dismissed.');
        _isShowingAd = false;
        _appOpenAd = null;
        loadAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        print('App Open Ad failed to show: $error');
        _isShowingAd = false;
        _appOpenAd = null;
        loadAd();
      },
    );

    _isShowingAd = true;
    _appOpenAd!.show();
  }
}
