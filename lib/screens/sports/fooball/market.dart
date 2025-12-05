import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/fooball/betcodes.dart';
import 'package:onewinner/screens/sports/fooball/cornerkicks.dart';
import 'package:onewinner/screens/sports/fooball/daily2odds.dart';
import 'package:onewinner/screens/sports/fooball/market_tips.dart';

class MarketScreen extends StatelessWidget {
  const MarketScreen({Key? key}) : super(key: key);

  final List<Map<String, String>> market = const [
    {
      'title': 'Daily 2 Odds',
      'time': 'Win daily 2 Odds predictions',
      'image': 'assets/images/2odds.png',
      'pick': 'daily2odd',
    },

    {
      'title': 'Betcodes',
      'time': 'Win top betcode picks',
      'image': 'assets/images/betcode.png',
      'pick': 'betcode',
    },

    {
      'title': 'Over 1.5 goals',
      'time': 'Win over goals accumulator',
      'image': 'assets/images/goal.png',
      'pick': 'safertip_over_15',
    },

    {
      'title': 'Double Chance',
      'time': 'Win 1x2 accumulator',
      'image': 'assets/images/dc.png',
      'pick': 'safertip_dc',
    },
    {
      'title': 'Corner Kick Picks',
      'time': 'Safe corner kick tips',
      'image': 'assets/images/corner.png',
      'pick': 'corners',
    },

    {
      'title': 'Combo Picks',
      'time': 'Win combo picks',
      'image': 'assets/images/combo.png',
      'pick': 'tipsbet_combo_tips',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: market.length,
              itemBuilder: (context, index) {
                final match = market[index];

                return Container(
                  margin: const EdgeInsets.only(
                    bottom: 12,
                  ), // thickness of border
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [primaryGradient, secondaryGradient],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ), // your original card color
                    borderRadius: BorderRadius.circular(
                      12,
                    ), // slightly smaller radius
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: ListTile(
                      leading: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: primary,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Image.asset('${match['image']}'),
                        ),
                      ),
                      title: Text(
                        match['title']!,
                        style: const TextStyle(color: white, fontSize: 14),
                      ),
                      subtitle: Text(
                        match['time']!,
                        style: const TextStyle(
                          color: Color.fromARGB(255, 187, 187, 187),
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        color: secondary,
                        size: 16,
                      ),
                      onTap: () {
                        if (match['pick'] == 'corners') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => Cornerkicks()),
                          );
                        } else if (match['pick'] == 'daily2odd') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => Daily2odds()),
                          );
                        } else if (match['pick'] == 'betcode') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => Betcodes()),
                          );
                        } else {
                          // Default navigation
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MarketTips(
                                matchTitle: match['title']!,
                                pickType: match['pick']!,
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
