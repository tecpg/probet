import 'package:curved_labeled_navigation_bar/curved_navigation_bar.dart';
import 'package:curved_labeled_navigation_bar/curved_navigation_bar_item.dart';
import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/menu.dart';
import 'package:onewinner/screens/premium.dart';
import 'package:onewinner/screens/sports/predictions.dart';
import 'package:onewinner/screens/subscribe.dart' hide primary;

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  //State class
  int _page = 0;
  GlobalKey<CurvedNavigationBarState> _bottomNavigationKey = GlobalKey();
  bool isDeviceConnected = false;
  bool isAlertSet = false;
  final screens = [
    PredictionsScreen(),
    Premium(),
    SubscriptionScreen(),
    MenuScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: primary,
      child: ClipRect(
        child: Scaffold(
          extendBody: true,
          backgroundColor: primary,
          bottomNavigationBar: Theme(
            data: Theme.of(context).copyWith(
              iconTheme: IconThemeData(
                color: const Color.fromARGB(255, 255, 255, 255),
              ),
            ),
            child: CurvedNavigationBar(
              backgroundColor: const Color.fromARGB(0, 1, 1, 1),
              buttonBackgroundColor: secondary,
              color: const Color.fromARGB(255, 8, 24, 37),
              key: _bottomNavigationKey,
              items: [
                CurvedNavigationBarItem(child: Icon(Icons.home_filled)),
                CurvedNavigationBarItem(child: Icon(Icons.star)),
                CurvedNavigationBarItem(child: Icon(Icons.workspace_premium)),
                CurvedNavigationBarItem(child: Icon(Icons.person)),
              ],
              onTap: (index) {
                setState(() {
                  _page = index;
                });
              },
            ),
          ),
          body: screens[_page],
        ),
      ),
    );
  }
}
