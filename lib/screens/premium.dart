import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/vip_tips/pro_1x2.dart';
import 'package:onewinner/screens/vip_tips/pro_combo.dart';
import 'package:onewinner/subscription_manager.dart';

class Premium extends StatefulWidget {
  Premium({Key? key}) : super(key: key);

  @override
  State<Premium> createState() => _PremiumState();
}

class _PremiumState extends State<Premium> {
  bool isSubscribed = false;

  @override
  void initState() {
    super.initState();
    _checkSubscriptionStatus();
    // Listen to subscription changes globally
    SubscriptionManager.subscriptionStatus.addListener(() {
      setState(() {
        isSubscribed = SubscriptionManager.subscriptionStatus.value;
      });
    });
  }

  void _checkSubscriptionStatus() {
    var box = Hive.box('userBox');
    setState(() {
      isSubscribed = box.get('active_subscription', defaultValue: false);
    });
  }

  final List<Map<String, String>> market = const [
    {'title': 'Pro 1x2', 'time': 'Win 2 to 5 Odd tips'},
    {'title': 'Pro Combo', 'time': 'Win 3 to 5 Odd tips'},
    {'title': 'Champion Tips', 'time': 'NBA - Win 5 to 10 Odds'},
  ];

  final Map<String, Widget> screens = {
    'Pro 1x2': Pro1x2(),
    'Pro Combo': ProCombo(),
  };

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
        title: const Text(
          "Premium",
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
      body: Container(
        color: primary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 45,
                  backgroundColor: primary,
                  child: Image.asset(width: 50, 'assets/images/premium.png'),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/images/pro.png', width: 40, height: 15),
                const Text(
                  " Predictions",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check, color: secondary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Daily Pro Prediction Tips',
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
                  'Available only for Subscribers',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
            SizedBox(height: 36),
            // ✅ Show Active Subscription Text
            if (isSubscribed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Center(
                  child: Text(
                    "Active Subscription",
                    style: TextStyle(
                      color: secondary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: market.length,
                itemBuilder: (context, index) {
                  final match = market[index];

                  return GestureDetector(
                    onTap: () {
                      final title = match['title'];

                      if (!isSubscribed) {
                        // User is not subscribed → show dialog
                        showCupertinoDialog(
                          context: context,
                          builder: (_) => CupertinoAlertDialog(
                            title: const Text('Premium Package'),
                            content: const Padding(
                              padding: EdgeInsets.only(top: 8.0),
                              child: Text(
                                'This is a premium package available only for subscribers.',
                              ),
                            ),
                            actions: [
                              CupertinoDialogAction(
                                child: const Text('Ok'),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ],
                          ),
                        );
                      } else if (screens.containsKey(title)) {
                        // User is subscribed → open the premium screen
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => screens[title]!),
                        );
                      }
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            primaryGradient,
                            Color.fromARGB(255, 26, 45, 8),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Icon
                            Container(
                              width: 50,
                              height: 50,
                              decoration: const BoxDecoration(
                                color: secondaryGradient,
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Image.asset('assets/images/premium.png'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    match['title']!,
                                    style: const TextStyle(
                                      color: white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    match['time']!,
                                    style: const TextStyle(
                                      color: Color.fromARGB(255, 187, 187, 187),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // 🔓 Lock / Unlock icon
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color.fromARGB(255, 250, 217, 1),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.3),
                                    blurRadius: 4,
                                    offset: const Offset(1, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                isSubscribed ? Icons.lock_open : Icons.lock,
                                size: 18,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
