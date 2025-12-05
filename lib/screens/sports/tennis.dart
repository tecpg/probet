import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/tennis/tn_predictions.dart';
import 'package:onewinner/screens/sports/tennis/tn_upcoming.dart';

class Tennis extends StatefulWidget {
  const Tennis({super.key});

  @override
  State<Tennis> createState() => _TennisState();
}

class _TennisState extends State<Tennis> with SingleTickerProviderStateMixin {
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
              Tab(text: 'Today'),
              Tab(text: 'Predictions'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [TnUpcoming(), TnPredictions()],
          ),
        ),
      ],
    );
  }
}
