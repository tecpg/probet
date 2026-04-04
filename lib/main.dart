import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:onewinner/subscription_manager.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/config/constants.dart';
import 'package:onewinner/screens/splash_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:onewinner/screens/home.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  RequestConfiguration requestConfiguration = RequestConfiguration(
    testDeviceIds: ['c52b45dacf7db646ff01f0423fcdad4b'],
  );

  try {
    await MobileAds.instance.updateRequestConfiguration(requestConfiguration);
    await MobileAds.instance.initialize();
  } catch (e) {
    debugPrint("AdMob init failed: $e");
  }

  // Purchases SDK
  await Purchases.setDebugLogsEnabled(true);
  await Purchases.configure(PurchasesConfiguration(appleApiKey));

  OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
  OneSignal.initialize("080dec30-431d-4862-9dee-9d29d6c28759");
  OneSignal.Notifications.requestPermission(true);

  await Hive.initFlutter();
  await Hive.openBox('userBox');
  await Hive.openBox('fixturesBox'); // box to store fixtures
  await Hive.openBox('fixturesDetailsBox'); // box to store fixtures details

  await SubscriptionManager.init(); // <-- set initial value

  runApp(const App());
}

/// **************************************
/// ROOT MATERIAL APP
/// **************************************
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pro 1x2 Bet',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primaryColor: primary, fontFamily: 'CustomFont'),
      home: const SplashScreen(),
      // FIRST SCREEN
    );
  }
}

/// **************************************
///  MAIN LOGIC CLASS (NO MATERIALAPP HERE)
/// **************************************

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool isDeviceConnected = false;
  bool isAlertSet = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkForAppUpdate(context);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// **************************************
  /// RETURN HOME SCREEN HERE
  /// **************************************
  @override
  Widget build(BuildContext context) {
    return const SplashScreen(); // ← MAIN APP SCREEN
  }

  // ====================================================
  //               VERSION CHECK CODE
  // ====================================================

  Future<int> _getAppVersion() async {
    PackageInfo info = await PackageInfo.fromPlatform();
    return int.parse(info.buildNumber);
  }

  Future<void> checkForAppUpdate(BuildContext context) async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://www.kingsbettingtips.com/kbtapp-ios/bookings/app_update.php',
        ),
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        var result = data[0];

        bool priority = result['pirority'] ?? false;
        int newVersionCode = result['newVersionCode'] ?? 0;
        String updateLink = result['link'] ?? '';
        String heading = result['heading'] ?? 'Update Available';
        String description = result['description'] ?? 'New version available.';

        int currentBuild = await _getAppVersion();

        if (newVersionCode > currentBuild) {
          showUpdateDialog(context, heading, description, updateLink, priority);
        }
      }
    } catch (e) {
      print('Update check failed: $e');
    }
  }

  void showUpdateDialog(
    BuildContext context,
    String heading,
    String description,
    String link,
    bool priority,
  ) {
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: Text(heading),
        content: Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Text(description),
        ),
        actions: [
          if (!priority)
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text("Later"),
            ),
          CupertinoDialogAction(
            onPressed: () {
              Navigator.pop(context);
              _launchURL(link);
            },
            child: const Text("Update Now"),
            isDestructiveAction: true,
          ),
        ],
      ),
    );
  }

  Future<void> _launchURL(String link) async {
    if (await checkConnectivity(context)) {
      final Uri url = Uri.parse(link);
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      }
    }
  }

  // ====================================================
  //               NETWORK CHECK
  // ====================================================

  Future<bool> checkConnectivity(BuildContext context) async {
    var result = await Connectivity().checkConnectivity();
    if (result == ConnectivityResult.none) {
      showDialogBox();
      return false;
    }
    return true;
  }

  void showDialogBox() {
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: const Text('No Connection'),
        content: const Text('Please check your internet connectivity'),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              isAlertSet = false;

              isDeviceConnected =
                  await InternetConnectionChecker().hasConnection;

              if (!isDeviceConnected && isAlertSet == false) {
                showDialogBox();
                isAlertSet = true;
              }
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
