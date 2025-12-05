import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;

class RewardedAdManager {
  RewardedAd? _rewardedAd;
  bool _isAdLoading = false;

  void loadAd() {
    if (_isAdLoading || _rewardedAd != null) return;

    _isAdLoading = true;
    RewardedAd.load(
      adUnitId: adsUnits.RewardedlAd, // Use your actual Ad Unit ID
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isAdLoading = false;
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          _isAdLoading = false;
        },
      ),
    );
  }

  void showAd(Function onRewarded, Function onAdNotAvailable) {
    if (_rewardedAd != null) {
      _rewardedAd!.show(
        onUserEarnedReward: (ad, reward) {
          onRewarded();
        },
      );
      _rewardedAd = null;
      loadAd(); // Preload the next ad
    } else {
      onAdNotAvailable();
    }
  }

  void loadAdWithCallback(Function(bool) onFinished) {
    if (_isAdLoading) {
      onFinished(false);
      return;
    }

    _isAdLoading = true;
    RewardedAd.load(
      adUnitId: adsUnits.RewardedlAd,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isAdLoading = false;
          onFinished(true);
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          _isAdLoading = false;
          onFinished(false);
        },
      ),
    );
  }

  bool get isAdReady => _rewardedAd != null;
}
