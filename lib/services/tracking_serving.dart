import 'dart:io';
import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';

class TrackingService {
  static bool isPersonalizedAds = false;
  static bool _initialized = false;

  static const _boxName = 'settings';
  static const _flagKey = 'tracking_shown';

  /// 🔥 Check if we should show pre-permission screen
  static Future<bool> shouldShowTrackingScreen() async {
    if (!Platform.isIOS) return false;

    final box = Hive.box(_boxName);

    // ✅ If already shown → NEVER show again
    if (box.get(_flagKey, defaultValue: false)) {
      return false;
    }

    final status = await AppTrackingTransparency.trackingAuthorizationStatus;

    // ✅ Only show if Apple hasn't decided yet
    return status == TrackingStatus.notDetermined;
  }

  /// 🔥 Mark screen as shown (call when user taps Continue)
  static Future<void> markTrackingShown() async {
    final box = Hive.box(_boxName);
    await box.put(_flagKey, true);
  }

  /// 🔥 Initialize tracking + ads
  static Future<void> init() async {
    if (_initialized) return;

    if (!Platform.isIOS) {
      await MobileAds.instance.initialize();
      _initialized = true;
      return;
    }

    var status = await AppTrackingTransparency.trackingAuthorizationStatus;

    if (status == TrackingStatus.notDetermined) {
      await Future.delayed(const Duration(milliseconds: 800));
      status = await AppTrackingTransparency.requestTrackingAuthorization();
    }

    isPersonalizedAds = status == TrackingStatus.authorized;

    await MobileAds.instance.initialize();

    _initialized = true;
  }
}
