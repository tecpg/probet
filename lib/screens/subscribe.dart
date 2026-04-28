import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/subscription_manager.dart';
import 'package:onewinner/color/colors.dart';
import 'package:purchases_flutter/models/entitlement_info_wrapper.dart';
import 'package:purchases_flutter/models/offerings_wrapper.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  int selectedPackage = 1;
  bool isLoading = true;
  int _selectedOption = -1;
  Offerings? _offerings;
  Map<String, EntitlementInfo> _entitlements = {};
  List<bool> _isLoadingList = [];
  late StreamSubscription subscription;
  bool isDeviceConnected = false;
  bool isAlertSet = false;
  bool isLoggedIn = false;
  bool hideContainer = false;

  @override
  void initState() {
    super.initState();
    _fetchOfferings();
    _loadEntitlements();
    _checkActiveSubscription();
  }

  Future<void> _fetchOfferings() async {
    try {
      Offerings offerings = await Purchases.getOfferings();
      if (mounted) {
        setState(() {
          _offerings = offerings;
          _isLoadingList = List.filled(
            offerings.current?.availablePackages.length ?? 0,
            false,
          );
        });
      }
    } catch (e) {
      print('Error fetching offerings: $e');
    }
  }

  void _handleError(dynamic e, List list) {
    print('Error fetching tips: $e');
    showDialogBox('Network error');
    if (mounted) {
      setState(() {
        list = [];
        isLoading = false;
      });
    }
  }

  Future<void> _purchasePackage(Package package, int index) async {
    setState(() {
      _isLoadingList[index] = true;
    });
    try {
      PurchaseResult result = await Purchases.purchasePackage(package);
      CustomerInfo customerInfo = result.customerInfo;

      String offeringName = customerInfo.entitlements.active.keys.first;
      print('Purchase successful: $offeringName');
      paymentDialogBox(
        'Purchase successful',
        'You have successfully subscribed to this package: $offeringName',
      );

      if (mounted) {
        setState(() {
          isLoading = false;
        });

        var box = Hive.box('userBox');
        await box.put('active_subscription', true);
        await SubscriptionManager.updateSubscription(true);

        if (mounted) setState(() {});
      }
    } catch (e) {
      if (e is PlatformException) {
        if (e.message != null &&
            e.message!.contains('Purchase was cancelled.')) {
          print('Purchase was cancelled');
          paymentDialogBox('Purchase cancelled', 'The purchase was cancelled.');
        } else {
          print('Error purchasing package: ${e.message}');
          paymentDialogBox('Error purchasing package', '${e.message}');
        }
      } else {
        print('Unknown error: $e');
        paymentDialogBox('Unknown error', '$e');
      }
    } finally {
      setState(() {
        _isLoadingList[index] = false;
      });
    }
  }

  Future<void> _checkActiveSubscription() async {
    try {
      CustomerInfo customerInfo = await Purchases.getCustomerInfo();
      bool hasActiveSubscription = customerInfo.entitlements.active.isNotEmpty;
      var box = Hive.box('userBox');

      if (hasActiveSubscription) {
        await box.put('active_subscription', true);
        await SubscriptionManager.updateSubscription(true);
        print('✅ User has an active subscription');
      } else {
        await box.put('active_subscription', false);
        await SubscriptionManager.updateSubscription(false);
        print('❌ User does not have an active subscription');
      }
    } catch (e) {
      print('Error fetching customer info: $e');
    }
  }

  Future<void> _restorePurchases() async {
    try {
      CustomerInfo restoredInfo = await Purchases.restorePurchases();
      bool hasActiveSubscription = restoredInfo.entitlements.active.isNotEmpty;

      if (hasActiveSubscription) {
        print('User has an active subscription after restoration');
        restoredInfo.entitlements.active.forEach((key, entitlement) {
          print('Active Entitlement: ${entitlement.identifier}');
          print('Expires on: ${entitlement.expirationDate}');
          _loadEntitlements();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green,
            content: const Text('Subscription restored successfully!'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.orange,
            content: const Text('No active subscription found'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
        print('User does not have an active subscription after restoration');
      }
    } catch (e) {
      print('Error restoring purchases: $e');
    }
  }

  Future<void> _loadEntitlements() async {
    final entitlements = await _getEntitlementPackageName();
    if (mounted) {
      setState(() {
        _entitlements = entitlements;
      });

      if (entitlements.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _showPopupDialog(context, entitlements);
          }
        });
      }
    }
  }

  Future<Map<String, EntitlementInfo>> _getEntitlementPackageName() async {
    try {
      CustomerInfo customerInfo = await Purchases.getCustomerInfo();
      if (customerInfo.entitlements.active.isNotEmpty) {
        return customerInfo.entitlements.active;
      } else {
        print('No active entitlements found.');
        return {};
      }
    } catch (e) {
      print('Error fetching customer info: $e');
      return {};
    }
  }

  void _showPopupDialog(
    BuildContext context,
    Map<String, EntitlementInfo> _entitlements,
  ) {
    showCupertinoDialog(
      context: context,
      builder: (BuildContext context) {
        return CupertinoAlertDialog(
          title: const Text(
            'You are on the Premium Plan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            children: _entitlements.entries.map((entry) {
              final entitlement = entry.value;
              final String entitlementIdentifier = entitlement.identifier;
              final DateTime? expirationDate =
                  entitlement.expirationDate != null
                  ? DateTime.parse(entitlement.expirationDate!).toLocal()
                  : null;
              final String expirationDateOnly = expirationDate != null
                  ? '${expirationDate.year}-${expirationDate.month}-${expirationDate.day}'
                  : 'N/A';

              return CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.lock_open_fill),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'You are already on $entitlementIdentifier plan. Go back now',
                              style: const TextStyle(
                                fontSize: 12,
                                color: CupertinoColors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              );
            }).toList(),
          ),
          actions: [
            CupertinoDialogAction(
              child: const Text('Okay'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_offerings == null) {
      return Scaffold(
        appBar: AppBar(
          iconTheme: IconThemeData(color: primary),
          backgroundColor: primary,
        ),
        backgroundColor: primary,
        body: const Center(
          child: CupertinoActivityIndicator(
            radius: 15, // Adjust size (default is 10)
            color: secondary, // Optional: color for iOS 17+
          ),
        ),
      );
    }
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
        title: const Text(
          "Subscribe",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Premium Icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.amber.withOpacity(0.15),
                    Colors.amber.withOpacity(0.05),
                  ],
                ),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.amber.withOpacity(0.3)),
              ),
              child: Image.asset(
                'assets/images/pro_games.png',
                width: 80,
                height: 80,
              ),
            ),
            const SizedBox(height: 16),

            // Title
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "GO ",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Image.asset('assets/images/pro.png', width: 45, height: 18),
              ],
            ),
            const SizedBox(height: 16),

            // Benefits
            _buildBenefitRow(Icons.check_circle, 'Access to Pro Tips'),
            const SizedBox(height: 10),
            _buildBenefitRow(Icons.check_circle, 'Ad-free Experience'),
            const SizedBox(height: 10),
            _buildBenefitRow(Icons.check_circle, 'Early Access to Predictions'),
            const SizedBox(height: 10),
            _buildBenefitRow(Icons.check_circle, 'Higher Success Rate Tips'),

            const SizedBox(height: 32),

            // Section Title
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                "Choose Your Plan",
                style: TextStyle(
                  color: Colors.amber,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Subscription Packages
            ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _offerings!.current!.availablePackages.length,
              itemBuilder: (context, index) {
                final package = _offerings!.current!.availablePackages[index];
                return _buildPackageCard(
                  index,
                  package.storeProduct.title,
                  package.storeProduct.description,
                  package.storeProduct.priceString,
                  package,
                );
              },
            ),

            const SizedBox(height: 24),

            // Subscribe Button
            GradientSubscribeButton(
              onPressed: () {
                if (_selectedOption == -1) {
                  paymentDialogBox(
                    "Select a Plan",
                    "Please choose a subscription plan.",
                  );
                  return;
                }
                final selectedPackage =
                    _offerings!.current!.availablePackages[_selectedOption];
                _purchasePackage(selectedPackage, _selectedOption);
              },
            ),

            const SizedBox(height: 20),

            // Restore Button
            GestureDetector(
              onTap: _restorePurchases,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 24,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Text(
                  "Restore Subscription",
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Legal Links
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegalLink(
                  "Terms",
                  'https://www.bettingtipsnet.com/ios/bookings/legal/terms.php',
                ),
                Container(
                  width: 1,
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: Colors.white24,
                ),
                _buildLegalLink(
                  "Privacy",
                  'https://www.bettingtipsnet.com/ios/bookings/legal/policy.php',
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Terms Text
            const Text(
              "Payment is charged to users account at confirmation of purchase. This is not a free trial product. Subscription will automatically renew at the end of your billing period. You can cancel your subscription anytime by going into App Store account settings.",
              style: TextStyle(color: Colors.white38, fontSize: 10),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow(IconData icon, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 16, color: Colors.green),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      ],
    );
  }

  Widget _buildLegalLink(String title, String url) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri);
        }
      },
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white54,
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildPackageCard(
    int value,
    String title,
    String subtitle,
    String price,
    Package package,
  ) {
    bool isSelected = _selectedOption == value;
    bool isRecommended = value == 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF1A2F2A), const Color(0xFF0E1E1A)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? Colors.amber : Colors.white.withOpacity(0.08),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: () {
              setState(() => _selectedOption = value);
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Radio/Check indicator
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.amber : Colors.white54,
                        width: 2,
                      ),
                    ),
                    child: isSelected
                        ? Center(
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: Colors.amber,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          price,
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (isRecommended)
            Positioned(
              right: 12,
              top: -8,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.amber, Colors.orange],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  "Recommended",
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void showDialogBox(String msg) => showCupertinoDialog<String>(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: const Text('Error Occured'),
      content: Text(msg),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            Navigator.pop(context, 'Cancel');
            setState(() => isAlertSet = false);
            isDeviceConnected = await InternetConnectionChecker().hasConnection;
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );

  void paymentDialogBox(String title, String msg) =>
      showCupertinoDialog<String>(
        context: context,
        builder: (BuildContext context) => CupertinoAlertDialog(
          title: Text(title),
          content: Text(msg),
          actions: <Widget>[
            TextButton(
              onPressed: () async {
                Navigator.pop(context, 'Cancel');
                setState(() => isAlertSet = false);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
}

class GradientSubscribeButton extends StatefulWidget {
  final VoidCallback onPressed;
  const GradientSubscribeButton({super.key, required this.onPressed});

  @override
  State<GradientSubscribeButton> createState() =>
      _GradientSubscribeButtonState();
}

class _GradientSubscribeButtonState extends State<GradientSubscribeButton> {
  int _colorIndex = 0;
  late Timer _timer;

  final List<List<Color>> _gradients = [
    [Color(0xFF2BD46C), const Color(0xFF1A2F2A)],
    [const Color(0xFF1A2F2A), Color(0xFF2BD46C)],
    [Color(0xFF2BD46C), Colors.lightGreenAccent],
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      setState(() {
        _colorIndex = (_colorIndex + 1) % _gradients.length;
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onPressed,
      borderRadius: BorderRadius.circular(30),
      child: AnimatedContainer(
        duration: const Duration(seconds: 2),
        curve: Curves.easeInOut,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _gradients[_colorIndex],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.green.withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Center(
          child: Text(
            "Subscribe Now",
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
