import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

class SubscriptionManager {
  static ValueNotifier<bool> subscriptionStatus = ValueNotifier(false);

  static Future<void> init() async {
    var box = Hive.box('userBox');
    bool isSubscribed = box.get('active_subscription', defaultValue: false);
    subscriptionStatus.value = isSubscribed;
  }

  static Future<void> updateSubscription(bool value) async {
    var box = Hive.box('userBox');
    await box.put('active_subscription', value);
    subscriptionStatus.value = value; // notify all listeners
  }
}
