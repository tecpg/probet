import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/fooball/betcodes.dart';
import 'package:onewinner/screens/sports/fooball/daily2odds.dart';
import 'package:onewinner/screens/sports/fooball/match_details.dart';
import 'upcoming_details.dart'; // Your prediction detail screen
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';

import 'package:intl/intl.dart';
import 'package:async/async.dart';

class UpcomingScreen extends StatefulWidget {
  const UpcomingScreen({Key? key}) : super(key: key);

  @override
  State<UpcomingScreen> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends State<UpcomingScreen> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List upcoming_tips = [];
  CancelableOperation? _fetchUpcomingOperation;

  final List<Map<String, String>> tools = const [];
  @override
  void initState() {
    super.initState();

    _checkConnectivityAndfetchSmartTips();
  }

  Future<void> fetchUpcoming() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }
    final url = Uri.parse(
      "https://www.bettingtipsnet.com/ios/onewinner/get_top_match.php",
    );

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);

        if (decoded['error'] == false) {
          final List<dynamic> data = decoded['data'];

          setState(() {
            _isLoading = false;
            upcoming_tips = data.take(4).map<Map<String, String>>((item) {
              final castedItem = (item as Map).cast<String, dynamic>();
              return castedItem.map(
                (key, value) => MapEntry(key, value?.toString() ?? ''),
              );
            }).toList();
          });
          print(upcoming_tips);
        } else {
          print('⚠️ Server message: ${decoded['message']}');
        }
      } else {
        print('❌ Failed to fetch data: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Exception occurred: $e');
    }
  }

  Future<void> _checkConnectivityAndfetchSmartTips() async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchUpcomingOperation = CancelableOperation.fromFuture(fetchUpcoming());
    } else {
      _showMessage("No internet connection");
    }
  }

  @override
  void dispose() {
    _fetchUpcomingOperation?.cancel();
    super.dispose();
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: white)),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _isLoading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: CupertinoActivityIndicator(
                      radius: 15, // Adjust size (default is 10)
                      color: secondary, // Optional: color for iOS 17+
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: CarouselSlider(
                    options: CarouselOptions(
                      height: 150,
                      enlargeCenterPage: true,
                      enableInfiniteScroll: true,
                      autoPlay: true,
                    ),
                    items: upcoming_tips.map((match) {
                      String dateTimeString =
                          match['date_time'] ?? ''; // e.g. "29 Sept, 17:00"

                      List<String> parts = dateTimeString.split(',');

                      String matchDate = parts.isNotEmpty
                          ? parts[0].trim()
                          : '';
                      String matchTime = parts.length > 1
                          ? parts[1].trim()
                          : '00:00';

                      final fixture = match['fixture'] ?? '';
                      final teams = fixture.split(' vs ');

                      final homeTeam = teams.isNotEmpty
                          ? teams[0].trim()
                          : 'Home';
                      final awayTeam = teams.length > 1
                          ? teams[1].trim()
                          : 'Away';

                      return Builder(
                        builder: (BuildContext context) {
                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      MatchDetailsScreen(match: match),
                                ),
                              );
                            },
                            child: Card(
                              color: const Color.fromARGB(120, 10, 32, 49),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              elevation: 1,
                              child: Container(
                                width: MediaQuery.of(context).size.width * 0.8,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color.fromARGB(128, 46, 89, 3),
                                      Color.fromARGB(120, 22, 72, 111),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    /// Top Row: Logos + Team Names + Competition
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        /// Home Team Column
                                        Flexible(
                                          flex: 3,
                                          child: Column(
                                            children: [
                                              Image.network(
                                                match['team1_flag'] ?? '',
                                                width: 30,
                                                height: 30,
                                              ),
                                              const SizedBox(height: 4),
                                              SizedBox(
                                                width: 80,
                                                child: Text(
                                                  homeTeam,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        /// Competition Info Column (middle)
                                        Flexible(
                                          flex: 4,
                                          child: Column(
                                            children: [
                                              Text(
                                                match['competition'] ??
                                                    'Competition Name',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                matchDate,
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 10,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                matchTime,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        /// Away Team Column
                                        Flexible(
                                          flex: 3,
                                          child: Column(
                                            children: [
                                              Image.network(
                                                match['team2_flag'] ?? '',
                                                width: 30,
                                                height: 30,
                                              ),
                                              const SizedBox(height: 4),
                                              SizedBox(
                                                width: 80,
                                                child: Text(
                                                  awayTeam,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          decoration: BoxDecoration(
                                            color: const Color.fromARGB(
                                              115,
                                              10,
                                              32,
                                              49,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ), // <-- Change the radius as needed
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(4.0),
                                            child: Row(
                                              children: [
                                                Text(
                                                  'R: ',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                Text(
                                                  match['team1_rate'],
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            Text(
                                              'Odd: ',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: white,
                                                fontSize: 12,
                                              ),
                                            ),
                                            Text(
                                              match['odds'],
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                color: secondary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: const Color.fromARGB(
                                              115,
                                              10,
                                              32,
                                              49,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ), // <-- Change the radius as needed
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(4.0),
                                            child: Row(
                                              children: [
                                                Text(
                                                  'R: ',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                Text(
                                                  match['team2_rate'],
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }).toList(),
                  ),
                ),

          // ✅ Additional content under the slider
          const Padding(
            padding: EdgeInsets.only(top: 24, bottom: 12, left: 16),
            child: Text(
              'Daily Predictions',
              style: TextStyle(
                color: white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              itemCount: tools.length,
              itemBuilder: (context, index) {
                final match = tools[index];

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [primaryGradient, secondaryGradient],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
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
                          child: Image.asset(match['image']!),
                        ),
                      ),
                      title: Text(
                        match['title']!,
                        style: TextStyle(color: white, fontSize: 14),
                      ),
                      subtitle: Text(
                        match['time']!,
                        style: const TextStyle(
                          color: Color.fromARGB(255, 187, 187, 187),
                          fontSize: 12,
                        ),
                      ),
                      trailing: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_ios,
                          color: secondary,
                          size: 16,
                        ),
                      ),
                      onTap: () {
                        // 🧭 Navigate based on title or index
                        switch (match['title']) {
                          case 'Daily 2 Odds':
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => Daily2odds()),
                            );
                            break;

                          case 'Accumulator':
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => Daily2odds()),
                            );
                            break;

                          case 'Betcodes':
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => Betcodes()),
                            );
                            break;

                          default:
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text("Screen not implemented yet"),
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
