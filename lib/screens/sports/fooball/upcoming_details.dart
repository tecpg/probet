import 'package:flutter/material.dart';
import 'package:onewinner/color/colors.dart';

class UpcomingDetails extends StatelessWidget {
  final String matchTitle;

  const UpcomingDetails({super.key, required this.matchTitle});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(matchTitle), backgroundColor: primary),
      body: Center(
        child: Text(
          'Prediction details for $matchTitle',
          style: TextStyle(fontSize: 18, color: primary),
        ),
      ),
    );
  }
}
