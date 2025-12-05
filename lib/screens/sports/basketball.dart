import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/basketball/bb_predictions.dart';
import 'package:onewinner/screens/sports/basketball/bb_upcoming.dart';

class Basketball extends StatefulWidget {
  const Basketball({super.key});

  @override
  State<Basketball> createState() => _BasketballState();
}

class _BasketballState extends State<Basketball>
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
              Tab(text: 'Upcoming'),
              Tab(text: 'Predictions'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [BbUpcoming(), BbPredictions()],
          ),
        ),
      ],
    );
  }
}
