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
  int selectedPackage = 1; // 0 = Weekly, 1 = Monthly, 2 = 3 Months
  bool isLoading = true;
  int _selectedOption = 0; // Non-nullable int with default value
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
      // Handle error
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

  void _handleAction() {
    if (mounted) {
      // Access context or perform actions only if widget is still mounted
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Action performed')));
    }
  }

  Future<void> _purchasePackage(Package package, int index) async {
    setState(() {
      _isLoadingList[index] = true;
    });
    try {
      PurchaseResult result = await Purchases.purchasePackage(package);
      CustomerInfo customerInfo = result.customerInfo;

      // Handle successful purchase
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

        // Optionally, refresh UI if needed
        if (mounted) setState(() {});
      }
    } catch (e) {
      if (e is PlatformException) {
        if (e.message != null &&
            e.message!.contains('Purchase was cancelled.')) {
          // Handle purchase cancellation
          print('Purchase was cancelled');
          paymentDialogBox('Purchase cancelled', 'The purchase was cancelled.');
        } else {
          // Handle other known purchase errors
          print('Error purchasing package: ${e.message}');
          paymentDialogBox('Error purchasing package', '${e.message}');
        }
      } else {
        // Handle unknown errors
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

      // Check if there are any active entitlements
      bool hasActiveSubscription = customerInfo.entitlements.active.isNotEmpty;

      // Open Hive box
      var box = Hive.box('userBox');
      if (hasActiveSubscription) {
        // Save active subscription status in Hive
        await box.put('active_subscription', true);
        await SubscriptionManager.updateSubscription(true);

        print('✅ User has an active subscription');
        customerInfo.entitlements.active.forEach((key, entitlement) {
          print('Active Entitlement: ${entitlement.identifier}');
          print('Expires on: ${entitlement.expirationDate}');
        });
      } else {
        // Save inactive subscription status in Hive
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

      // Check if there are any active entitlements
      bool hasActiveSubscription = restoredInfo.entitlements.active.isNotEmpty;

      if (hasActiveSubscription) {
        // The user has an active subscription

        print('User has an active subscription after restoration');
        // You can further check the details if needed
        restoredInfo.entitlements.active.forEach((key, entitlement) {
          print('Active Entitlement: ${entitlement.identifier}');
          print('Expires on: ${entitlement.expirationDate}');

          _loadEntitlements();
        });
      } else {
        if (mounted) {
          // The user does not have an active subscription
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: primary,
              content: Text(
                'You do not have an active subscription after restoration',
              ),
            ),
          );
        }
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
        // Show the popup dialog as soon as the widget is initialized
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
            children: [
              ..._entitlements.entries.map((entry) {
                final entitlement = entry.value;
                final String entitlementIdentifier = entitlement.identifier;
                final String packageName = entitlement.productIdentifier;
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
                                'You are already on ${entitlementIdentifier} plan. Go back now',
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
            ],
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(width: 150, 'assets/images/pro_games.png'),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "GO ",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Image.asset('assets/images/pro.png', width: 40, height: 15),
              ],
            ),

            const SizedBox(height: 8),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check, color: secondary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Access to Pro Tips',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check, color: secondary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Ad-free Experience',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
            SizedBox(height: 24),
            const Text(
              "Choose Your Plan",
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 💰 Subscription Packages
                ListView.builder(
                  physics: NeverScrollableScrollPhysics(),
                  shrinkWrap: true,
                  padding: EdgeInsets.zero, // remove ListView default padding
                  itemCount: _offerings!.current!.availablePackages.length,
                  itemBuilder: (context, index) {
                    final package =
                        _offerings!.current!.availablePackages[index];

                    return buildOptionRow(
                      index,
                      package.storeProduct.title,
                      package.storeProduct.description,
                      package.storeProduct.priceString,
                      package,
                    );
                  },
                ),

                SizedBox(height: 20), // optional, small spacing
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
              ],
            ),
            const SizedBox(height: 40), // extra spacing for scroll end
            // Display the selected widget
            GestureDetector(
              onTap: () {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: secondary,
                      content: Text(
                        'Checking for active subscription...',
                        style: TextStyle(color: primary),
                      ),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
                _restorePurchases();
              },
              child: SizedBox(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color.fromARGB(255, 29, 68, 98),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.all(Radius.circular(50)),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                    child: Text(
                      "Restore Subscription",
                      style: TextStyle(
                        color: white,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 20,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        final url = Uri.parse(
                          'https://www.bettingtipsnet.com/ios/bookings/legal/terms.php',
                        );
                        bool isDeviceConnected = false;
                        isDeviceConnected =
                            await InternetConnectionChecker().hasConnection;
                        if (isDeviceConnected) {
                          if (await canLaunchUrl(url)) {
                            launchUrl(url);
                          } else {
                            // ignore: avoid_print
                            print("Can't launch $url");
                          }
                        }
                      },
                      child: const Text(
                        "Terms and Conditions",
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        final url = Uri.parse(
                          'https://www.bettingtipsnet.com/ios/bookings/legal/policy.php',
                        );

                        bool isDeviceConnected = false;
                        isDeviceConnected =
                            await InternetConnectionChecker().hasConnection;
                        if (isDeviceConnected) {
                          if (await canLaunchUrl(url)) {
                            launchUrl(url);
                          } else {
                            // ignore: avoid_print
                            print("Can't launch $url");
                          }
                        }
                      },
                      child: const Text(
                        "Privacy Policy",
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                          fontSize: 12, // Optional for emphasis
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 10, horizontal: 20),
                child: Text(
                  "Payment is charged to users account at confirmation of purchase. This is not a free trial product. Subscription will automatically renew at the end of your billing period. You can cancel your subscription anytime by going into App Store account settings.",
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center, // Centers text horizontally
                ),
              ),
            ),
            const SizedBox(height: 40), // extra spacing for scroll end
          ],
        ),
      ),
    );
  }

  Widget buildOptionRow(
    int value,
    String title,
    String subtitle,
    String price,
    Package package,
  ) {
    bool isSelected = _selectedOption == value;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Center(
          child: GestureDetector(
            onTap: () {
              setState(() => _selectedOption = value);
            },
            child: Container(
              width: MediaQuery.of(context).size.width * 0.85,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? secondary
                      : const Color.fromARGB(255, 29, 68, 98),
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Theme(
                    data: Theme.of(context).copyWith(
                      checkboxTheme: CheckboxThemeData(
                        side: MaterialStateBorderSide.resolveWith((states) {
                          return BorderSide(color: secondary, width: 2);
                        }),
                        fillColor: MaterialStateProperty.resolveWith((states) {
                          return states.contains(MaterialState.selected)
                              ? secondary
                              : Colors.transparent;
                        }),
                        checkColor: MaterialStateProperty.all(Colors.white),
                      ),
                    ),
                    child: Checkbox(
                      value: isSelected,
                      onChanged: (_) {
                        setState(() => _selectedOption = value);
                      },
                    ),
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          price,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (value == 1)
          Positioned(
            right: 30,
            top: -10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color.fromARGB(255, 250, 217, 1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                "Recommended",
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> checkConnectivity(BuildContext context) async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
    } else {}
  }

  showDialogBox(String msg) => showCupertinoDialog<String>(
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
            // if (!isDeviceConnected && isAlertSet == false) {
            //   showDialogBox();
            //   setState(() => isAlertSet = true);
            // }
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );

  paymentDialogBox(String title, String msg) => showCupertinoDialog<String>(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(msg),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            Navigator.pop(context, 'Cancel');
            setState(() => isAlertSet = false);
            isDeviceConnected = await InternetConnectionChecker().hasConnection;
            // if (!isDeviceConnected && isAlertSet == false) {
            //   showDialogBox();
            //   setState(() => isAlertSet = true);
            // }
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
    [Color(0xFF2BD46C), primaryGradient],
    [secondaryGradient, Color(0xFF2BD46C)],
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
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(seconds: 2),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(vertical: 14),
        width: 300,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _gradients[_colorIndex],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            const Center(
              child: Text(
                "Subscribe Now",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
