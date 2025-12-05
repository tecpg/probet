import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/basketball.dart';
import 'package:onewinner/screens/sports/hockey.dart';
import 'package:onewinner/screens/sports/football.dart';
import 'package:onewinner/screens/sports/tennis.dart';

class Games extends StatefulWidget {
  const Games({super.key});

  @override
  State<Games> createState() => _GamesState();
}

class _GamesState extends State<Games>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  TabController? _tabController;

  @override
  void initState() {
    super.initState();

    _tabController = TabController(length: 4, vsync: this);
    _tabController!.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primary,

      appBar: AppBar(
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF122E1D), // Start color
                primary, // End color
              ],
            ),
          ),
        ),
        title: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.all(4.0),
            child: Image.asset('assets/images/pro.png', width: 40, height: 15),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 0.0),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(),
              tabs: List.generate(
                4,
                (index) => _buildTabItem(
                  ["Football", "Basketball", "Tennis", "Hockey"][index],
                  index,
                ),
              ),
            ),
          ),
        ),
      ),

      body: TabBarView(
        controller: _tabController,
        children: [Football(), Basketball(), Tennis(), Hockey()],
      ),
    );
  }

  Widget _buildTabItem(String title, int index) {
    bool isSelected = _tabController?.index == index;

    // Define icons for each tab
    final List<IconData> tabIcons = [
      Icons.sports_soccer, // Football
      Icons.sports_basketball, // Basketball
      Icons.sports_tennis, // Tennis
      Icons.sports_hockey, // Cricket
    ];

    return GestureDetector(
      onTap: () => _tabController?.animateTo(index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
        decoration: BoxDecoration(
          color: isSelected ? secondary : offbutton,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              tabIcons[index],
              size: 18,
              color: isSelected ? primary : white_100,
            ),
            const SizedBox(width: 6),
            Text(
              title.trim(),
              style: TextStyle(
                color: isSelected ? primary : white_100,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
