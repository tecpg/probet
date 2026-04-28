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
  int _page = 0;
  bool isDeviceConnected = false;
  bool isAlertSet = false;

  final screens = [
    const PredictionsScreen(),
    const PremiumPredictionsScreen(),
    const SubscriptionScreen(),
    const MenuScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primary,
      body: screens[_page],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _page,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF081825),
        selectedItemColor: secondary,
        unselectedItemColor: Colors.white54,
        selectedFontSize: 12,
        unselectedFontSize: 11,
        elevation: 8,
        onTap: (index) {
          setState(() {
            _page = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.star), label: 'Premium'),
          BottomNavigationBarItem(
            icon: Icon(Icons.workspace_premium),
            label: 'Subscribe',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Menu'),
        ],
      ),
    );
  }
}
