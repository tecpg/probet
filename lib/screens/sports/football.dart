import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/fooball/market.dart';
import 'package:onewinner/screens/sports/fooball/predictions.dart';
import 'package:onewinner/screens/sports/fooball/upcoming.dart';

class Football extends StatefulWidget {
  const Football({super.key});

  @override
  State<Football> createState() => _FootballState();
}

class _FootballState extends State<Football>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: primary,
          child: TabBar(
            controller: _tabController,
            labelColor: secondary,
            unselectedLabelColor: white_100,
            indicatorColor: secondary,
            dividerColor: primary,
            tabs: const [
              // Tab(text: 'Matches'),
              Tab(text: 'Market'),
              Tab(text: 'Predictions'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              //
              MarketScreen(),
              //UpcomingScreen(),
              PredictionsScreen(),
            ],
          ),
        ),
      ],
    );
  }
}
