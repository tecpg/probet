import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/hockey/hk_predictions.dart';
import 'package:onewinner/screens/sports/hockey/hk_upcoming.dart';
import 'package:onewinner/screens/sports/tennis/tn_predictions.dart';
import 'package:onewinner/screens/sports/tennis/tn_upcoming.dart';

class Hockey extends StatefulWidget {
  const Hockey({super.key});

  @override
  State<Hockey> createState() => _CricketState();
}

class _CricketState extends State<Hockey> with SingleTickerProviderStateMixin {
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
            dividerColor: primary,
            indicatorColor: secondary,
            tabs: const [
              Tab(text: 'Upcoming'),
              Tab(text: 'Predictions'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [HkUpcoming(), HkPredictions()],
          ),
        ),
      ],
    );
  }
}
