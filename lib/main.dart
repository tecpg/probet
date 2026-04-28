import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:onewinner/config/app_lifecycle_reactor.dart';
import 'package:onewinner/config/app_open_ad_manager.dart';
import 'package:onewinner/services/notification_service.dart';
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

  // Initialize AdMob
  RequestConfiguration requestConfiguration = RequestConfiguration(
    testDeviceIds: ['c52b45dacf7db646ff01f0423fcdad4b'],
  );

  try {
    await MobileAds.instance.updateRequestConfiguration(requestConfiguration);
    await MobileAds.instance.initialize();
  } catch (e) {
    debugPrint("AdMob init failed: $e");
  }

  // Initialize Purchases SDK
  await Purchases.setDebugLogsEnabled(true);
  await Purchases.configure(PurchasesConfiguration(appleApiKey));

  // ✅ Initialize OneSignal using your NotificationService
  final notificationService = NotificationService();
  await notificationService.initialize();

  // Initialize Hive
  await Hive.initFlutter();
  await Hive.openBox('settings');
  await Hive.openBox('userBox');
  await Hive.openBox('fixturesBox');
  await Hive.openBox('fixturesDetailsBox');

  await SubscriptionManager.init();

  runApp(const App());
}

/// **************************************
/// ROOT MATERIAL APP
/// **************************************
class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {
  final AppOpenAdManager _appOpenAdManager = AppOpenAdManager();
  late AppLifecycleReactor _appLifecycleReactor;
  bool isDeviceConnected = false;
  bool isAlertSet = false;

  @override
  void initState() {
    super.initState();
    _appLifecycleReactor = AppLifecycleReactor(
      appOpenAdManager: _appOpenAdManager,
    );
    _appLifecycleReactor.listenToAppStateChanges();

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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pro 1x2 Bet',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primaryColor: primary, fontFamily: 'CustomFont'),
      home: const SplashScreen(),
    );
  }

  Future<int> _getAppVersion() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    print(packageInfo.buildNumber);
    return int.parse(packageInfo.buildNumber);
  }

  Future<void> checkForAppUpdate(BuildContext context) async {
    try {
      print('checking app update');
      final response = await http.get(
        Uri.parse(
          'https://www.bettingtipsnet.com/ios/onewinner/app_update.php',
        ),
      );

      if (response.statusCode == 200) {
        print('app update--------->>>>>>>>');
        List<dynamic> data = jsonDecode(response.body);
        var result = data[0];
        bool pirority = result['pirority'] ?? false;
        int newVersionCode = result['newVersionCode'] ?? 0;
        String updateLink = result['link'] ?? '';
        String heading = result['heading'] ?? 'Update Available';
        String description = result['description'] ?? 'New version available.';

        int currentBuildNumber = await _getAppVersion(); // code is 6 wh
        print(currentBuildNumber); // this returns 1 instead
        print('new version ${result['newVersionCode']}');
        if (newVersionCode > currentBuildNumber) {
          showUpdateDialog(context, heading, description, updateLink, pirority);
        }
      } else {
        throw Exception('Failed to check update status');
      }
    } catch (e) {
      print('Error checking update: $e');
    }
  }

  void showUpdateDialog(
    BuildContext context,
    String heading,
    String description,
    String updateLink,
    bool pirority,
  ) {
    showCupertinoDialog(
      context: context,
      builder: (BuildContext context) {
        return CupertinoAlertDialog(
          title: Text(heading),
          content: Padding(
            padding: const EdgeInsets.only(top: 16.0),
            child: Text(description),
          ),
          actions: [
            if (!pirority)
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context),
                child: const Text('Later'),
                isDefaultAction: true,
              ),
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(context);
                _launchURL(updateLink);
              },
              child: const Text('Update Now'),
              isDestructiveAction: true,
            ),
          ],
        );
      },
    );
  }

  Future<void> _launchURL(String link) async {
    if (await checkConnectivity(context)) {
      final Uri url = Uri.parse(link);
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      } else {
        print('Could not launch $url');
      }
    }
  }

  Future<bool> checkConnectivity(BuildContext context) async {
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult == ConnectivityResult.none) {
      showDialogBox();
      return false;
    } else {
      return true;
    }
  }

  void showDialogBox() => showCupertinoDialog<String>(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: const Text('No Connection'),
      content: const Text('Please check your internet connectivity'),
      actions: <Widget>[
        TextButton(
          onPressed: () async {
            Navigator.pop(context, 'Cancel');
            setState(() => isAlertSet = false);
            isDeviceConnected = await InternetConnectionChecker().hasConnection;
            if (!isDeviceConnected && isAlertSet == false) {
              showDialogBox();
              setState(() => isAlertSet = true);
            }
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
