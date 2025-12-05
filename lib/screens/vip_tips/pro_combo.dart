import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';
import 'package:flutter_svg/svg.dart';
import 'package:onewinner/api/apiService.dart';
import 'package:onewinner/color/colors.dart';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_picker_timeline/flutter_date_picker_timeline.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:intl/intl.dart';
import 'package:async/async.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:onewinner/screens/country_code.dart' as CountryData;
import 'package:onewinner/screens/market_prediction_dart.dart';

class ProCombo extends StatefulWidget {
  const ProCombo({super.key});

  @override
  State<ProCombo> createState() => _ProComboState();
}

class _ProComboState extends State<ProCombo> {
  bool _isLoading = true;
  bool isDeviceConnected = false;
  List tips = [];
  List resultTips = [];
  CancelableOperation? _fetchPrimaTipsOperation;
  CancelableOperation? _fetchPrimaTipsResultsOperation;

  final DateTime startDate = DateTime.now().subtract(Duration(days: 14));
  final DateTime endDate = DateTime.now();
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _checkConnectivityAndfetchPrimaTips();
  }

  @override
  void dispose() {
    _fetchPrimaTipsOperation?.cancel();
    _fetchPrimaTipsResultsOperation?.cancel();
    super.dispose();
  }

  Future<void> fetchPrimaTips() async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }

      String pick = 'vip_tips';
      print(pick);

      List<dynamic> picks = await ApiService.fetchProCombo(context, pick);

      if (picks.isEmpty) _showMessage('No picks yet!');
      picks = picks.reversed.toList();
      print(picks);

      if (mounted) {
        setState(() {
          tips = picks;
          _isLoading = false;
        });
      }
    } catch (e) {
      _handleError(e, tips);
    }
  }

  Future<void> fetchTipResults(String mDate) async {
    print(mDate);
    try {
      setState(() {
        _isLoading = true;
      });
      String pick = 'vip_tips';
      List<dynamic> pickResults = await ApiService.fetchProComboResult(
        context,
        mDate,
      );

      if (pickResults.isEmpty) _showMessage('No pick results yet!');
      if (mounted) {
        setState(() {
          resultTips = pickResults;
          _isLoading = false;
        });
      }
    } catch (e) {
      _handleError(e, resultTips);
    }
  }

  void _handleError(dynamic e, List list) {
    _showMessage('Network error');
    if (mounted) {
      setState(() {
        list.clear();
        _isLoading = false;
      });
    }
  }

  Future<void> _checkConnectivityAndfetchPrimaTips() async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchPrimaTipsOperation = CancelableOperation.fromFuture(
        fetchPrimaTips(),
      );
    } else {
      _showMessage("No internet connection");
    }
  }

  Future<void> _checkConnectivityAndfetchPrimaTipsResults(String mDate) async {
    isDeviceConnected = await InternetConnectionChecker().hasConnection;
    if (isDeviceConnected) {
      _fetchPrimaTipsResultsOperation = CancelableOperation.fromFuture(
        fetchTipResults(mDate),
      );
    } else {
      _showMessage("No internet connection");
    }
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: white)),
        backgroundColor: Colors.red,
      ),
    );
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return DateTime(
      date1.year,
      date1.month,
      date1.day,
    ).isAtSameMomentAs(DateTime(date2.year, date2.month, date2.day));
  }

  void _onSelectedDateChange(DateTime? date) async {
    if (date == null) return;

    final String formattedDate = DateFormat('dd-MM-yyyy').format(date);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _selectedDate = date;
      });

      if (_isSameDay(date, DateTime.now())) {
        _checkConnectivityAndfetchPrimaTips();
      } else {
        _checkConnectivityAndfetchPrimaTipsResults(formattedDate);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const int adFrequency = 10; // Show ad every 10 items

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF122E1D), primary],
            ),
          ),
        ),
        title: Text(
          'Pro Combo Tips',
          style: TextStyle(color: white, fontSize: 16),
        ),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: CircleAvatar(
              radius: 25,
              backgroundColor: const Color.fromARGB(0, 22, 45, 62),
              child: Center(
                child: SvgPicture.asset(
                  'assets/images/arrow_back.svg',
                  width: 16,
                  height: 12,
                  colorFilter: const ColorFilter.mode(
                    white_100,
                    BlendMode.srcIn, // to colorize SVG
                  ),
                ),
              ),
            ),
          ),
        ),
      ),

      backgroundColor: primary,

      body: Column(
        children: [
          // Date Picker
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: FlutterDatePickerTimeline(
              itemHeight: 40,
              unselectedItemWidth: 50,
              itemRadius: 8,
              unselectedItemBackgroundColor: offbutton,
              selectedItemBackgroundColor: secondary,
              startDate: startDate,
              endDate: endDate,
              initialSelectedDate: _selectedDate,
              selectedItemTextStyle: const TextStyle(
                color: primary,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              unselectedItemTextStyle: const TextStyle(
                color: white_100,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
              onSelectedDateChange: _onSelectedDateChange,
            ),
          ),

          const SizedBox(height: 10),

          // Main content area
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 15, // Adjust size (default is 10)
                      color: secondary, // Optional: color for iOS 17+
                    ),
                  )
                : (tips.isEmpty && resultTips.isEmpty)
                ? const Center(
                    child: Text(
                      "No tips available yet for the selected date.",
                      style: TextStyle(
                        color: Color.fromARGB(255, 192, 190, 190),
                        fontSize: 16,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8.0),
                    itemCount: _isSameDay(_selectedDate, DateTime.now())
                        ? tips.length
                        : resultTips.length,
                    itemBuilder: (context, index) {
                      return _isSameDay(_selectedDate, DateTime.now())
                          ? getMarketTips(context, tips[index], 'football.png')
                          : getMarketTipResults(
                              context,
                              resultTips[index],
                              'football.png',
                            );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

Widget getMarketTips(
  BuildContext context,
  Map<String, dynamic> data,
  String sport,
) {
  var league = data['league'];
  var fixture = data['fixtures'];
  var odd = data['odd'];
  var date = data['date'];
  var source = data['source'];
  var tipDescription = data['tip'];
  var flag = data['flag'].toString().toLowerCase();
  var time = data['match_time'].toString().replaceAll('GMT', '').trim();

  var score = data['score'];
  var result = data['result'];

  if (result == 'Won') {
  } else if (result == 'Lost') {
  } else {}

  List<String> scores = score.split(
    RegExp(r"\s*[:\-]\s*", caseSensitive: false),
  );

  // Assign the split parts to homeTeamScore and awayTeamScore
  String homeTeamScore = scores[0].trim();
  String awayTeamScore = scores.length > 1
      ? scores[1].replaceAll(".", "").trim()
      : '0'; // Default to '0' if score is malformed.

  // Split using a RegExp that matches any variation of "vs", case insensitive
  List<String> teams = fixture.split(
    RegExp(r" vs | VS | Vs ", caseSensitive: false),
  );

  String tip = PredictionData.getPredictionValue(tipDescription);

  String homeTeam = teams[0].trim();
  String awayTeam = teams.length > 1 ? teams[1].replaceAll(".", "").trim() : '';

  String flagString = flag;

  List<String> parts = flagString.split(' - ');

  var country = league.split(':').first.trim();
  String? countryCode = CountryData.getCountryCodeByName(country);

  return Card(
    color: const Color.fromARGB(179, 11, 37, 56),
    elevation: 0,
    clipBehavior: Clip.hardEdge,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🏀 Left Column (icon + date)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Image.asset(
                'assets/images/${sport}',
                fit: BoxFit.cover,
                width: 24,
              ),
              const SizedBox(height: 8),
              const Icon(
                Icons.alarm,
                size: 18,
                color: Color.fromARGB(255, 114, 124, 114),
              ),
              Text(
                formatDate(date, source),
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
              const SizedBox(height: 4),
              Text(
                time,
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
            ],
          ),

          // 🔹 Vertical Divider
          Container(
            width: 1.5,
            height: 80,
            margin: const EdgeInsets.symmetric(horizontal: 8.0),
            color: const Color.fromARGB(255, 32, 62, 86),
          ),

          // ⚽ Main Content (Country • League + Teams + Tip)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 6.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🏳️ Country & League
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 🟢 Circle with SVG flag
                      Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [primaryGradient, secondaryGradient],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: ClipOval(
                          child: countryCode != null && countryCode.isNotEmpty
                              ? SvgPicture.network(
                                  'https://flagcdn.com/${countryCode}.svg',
                                  width: 16,
                                  height: 16,
                                  fit: BoxFit.cover,
                                  placeholderBuilder: (context) => Image.asset(
                                    'assets/images/${sport}',
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Image.asset(
                                  'assets/images/football.png',
                                  width: 18,
                                  height: 18,
                                  fit: BoxFit.contain,
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          league,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color.fromARGB(255, 216, 216, 217),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // 🏟 Home + Away + Tip Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 🏠 Home & Away Teams
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homeTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              awayTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(1),
                              child: Row(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        "Prediction:",
                                        style: const TextStyle(
                                          color: secondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        tip,
                                        style: const TextStyle(
                                          color: white_100,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 🎯 TipDescription at Extreme Right
                      Padding(
                        padding: const EdgeInsets.all(1),
                        child: Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: offbutton,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(4.0),
                                child: Text(
                                  get70Percent(odd, source),
                                  style: const TextStyle(
                                    color: secondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget getMarketTipResults(
  BuildContext context,
  Map<String, dynamic> data,
  String sport,
) {
  var league = data['league'];
  var fixture = data['fixtures'];
  var odd = data['odd'];
  var date = data['date'];
  var source = data['source'];
  var tipDescription = data['tip'];
  var flag = data['flag'].toString().toLowerCase();
  var time = data['match_time'].toString().replaceAll('GMT', '').trim();

  var score = data['score'];
  var result = data['result'];

  if (result == 'Won') {
  } else if (result == 'Lost') {
  } else {}

  List<String> scores = score.split(
    RegExp(r"\s*[:\-]\s*", caseSensitive: false),
  );

  // Assign the split parts to homeTeamScore and awayTeamScore
  String homeTeamScore = scores[0].trim();
  String awayTeamScore = scores.length > 1
      ? scores[1].replaceAll(".", "").trim()
      : '0'; // Default to '0' if score is malformed.

  // Split using a RegExp that matches any variation of "vs", case insensitive
  List<String> teams = fixture.split(
    RegExp(r" vs | VS | Vs ", caseSensitive: false),
  );

  String tip = PredictionData.getPredictionValue(tipDescription);

  String homeTeam = teams[0].trim();
  String awayTeam = teams.length > 1 ? teams[1].replaceAll(".", "").trim() : '';

  String flagString = flag;

  List<String> parts = flagString.split(' - ');

  var country = league.split(':').first.trim();
  String? countryCode = CountryData.getCountryCodeByName(country);

  return Card(
    color: const Color.fromARGB(179, 11, 37, 56),
    elevation: 0,
    clipBehavior: Clip.hardEdge,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🏀 Left Column (icon + date)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Image.asset(
                'assets/images/${sport}',
                fit: BoxFit.cover,
                width: 24,
              ),
              const SizedBox(height: 8),
              const Icon(
                Icons.alarm,
                size: 18,
                color: Color.fromARGB(255, 114, 124, 114),
              ),
              Text(
                formatDate(date, source),
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
              const SizedBox(height: 4),
              Text(
                time,
                style: const TextStyle(color: white_100, fontSize: 10),
              ),
            ],
          ),

          // 🔹 Vertical Divider
          Container(
            width: 1.5,
            height: 80,
            margin: const EdgeInsets.symmetric(horizontal: 8.0),
            color: const Color.fromARGB(255, 32, 62, 86),
          ),

          // ⚽ Main Content (Country • League + Teams + Tip)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 6.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🏳️ Country & League
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 🟢 Circle with SVG flag
                      Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [primaryGradient, secondaryGradient],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: ClipOval(
                          child: countryCode != null && countryCode.isNotEmpty
                              ? SvgPicture.network(
                                  'https://flagcdn.com/${countryCode}.svg',
                                  width: 16,
                                  height: 16,
                                  fit: BoxFit.cover,
                                  placeholderBuilder: (context) => Image.asset(
                                    'assets/images/${sport}',
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Image.asset(
                                  'assets/images/football.png',
                                  width: 18,
                                  height: 18,
                                  fit: BoxFit.contain,
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          league,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color.fromARGB(255, 216, 216, 217),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // 🏟 Home + Away + Tip Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 🏠 Home & Away Teams
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homeTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              awayTeam,
                              style: const TextStyle(
                                color: white_100,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(1),
                              child: Row(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        "Prediction:",
                                        style: const TextStyle(
                                          color: secondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        tip,
                                        style: const TextStyle(
                                          color: white_100,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      color: offbutton,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Text(
                                        get70Percent(odd, source),
                                        style: const TextStyle(
                                          color: white_100,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 🎯 TipDescription at Extreme Right
                      Row(
                        children: [
                          Column(
                            children: [
                              Text(
                                homeTeamScore,
                                style: const TextStyle(
                                  color: Color.fromARGB(255, 62, 114, 150),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                awayTeamScore,
                                style: const TextStyle(
                                  color: Color.fromARGB(255, 62, 114, 150),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Icon(
                            result == 'Won'
                                ? Icons
                                      .check // ✅ Icon for Won
                                : result == 'Lost'
                                ? Icons
                                      .close // ❌ Icon for Lost
                                : Icons
                                      .help_outline, // ❔ Default for others/unknown
                            size: 18,
                            color: result == 'Won'
                                ? const Color.fromARGB(
                                    255,
                                    44,
                                    245,
                                    91,
                                  ) // Green for Won
                                : result == 'Lost'
                                ? const Color.fromARGB(
                                    255,
                                    245,
                                    44,
                                    44,
                                  ) // Red for Lost
                                : Colors.grey, // Grey for pending/unknown
                          ),
                          SizedBox(width: 8),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

String get70Percent(String odd, String source) {
  // Only calculate 70% if the source is vip_tips
  if (source == 'vip_tips') {
    final value = double.tryParse(odd);
    if (value != null) {
      return (value * 0.7).toStringAsFixed(2);
    }
  }

  // Default return if source is not vip_tips OR odd is invalid
  return odd;
}

String formatDate(String rawDate, String source) {
  try {
    if (source == 'vip_tips') {
      // rawDate example: 23-11-2025
      final parsedDate = DateFormat("dd-MM-yyyy").parse(rawDate);
      return DateFormat("d MMM").format(parsedDate); // → 23 Nov
    }

    if (source == 'safertip_over_15') {
      // rawDate example: 2025-11-23
      final parsedDate = DateFormat("yyyy-MM-dd").parse(rawDate);
      return DateFormat("d MMM").format(parsedDate); // → 23 Nov 2025
    }

    return rawDate;
  } catch (e) {
    return rawDate;
  }
}
