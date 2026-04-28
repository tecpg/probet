// subscription_manager.dart
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

class SubscriptionManager {
  static ValueNotifier<bool> subscriptionStatus = ValueNotifier<bool>(false);

  static Future<void> init() async {
    final box = Hive.box('userBox');
    final isActive = box.get('active_subscription', defaultValue: false);
    subscriptionStatus.value = isActive;
  }

  static Future<void> updateSubscription(bool isActive) async {
    final box = Hive.box('userBox');
    await box.put('active_subscription', isActive);
    subscriptionStatus.value = isActive;
  }
}
