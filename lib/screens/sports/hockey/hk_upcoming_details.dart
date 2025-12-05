import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:intl/intl.dart';
import 'package:onewinner/color/colors.dart';
import 'package:onewinner/screens/sports/basketball/bb_predictions.dart';

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:intl/intl.dart';
import 'package:onewinner/adsUnits.dart' as adsUnits;

class HkUpcomingDetails extends StatefulWidget {
  final String leagueName;
  final List<Map<String, dynamic>> leagueTips;

  const HkUpcomingDetails({
    super.key,
    required this.leagueName,
    required this.leagueTips,
  });

  @override
  State<HkUpcomingDetails> createState() => _HkUpcomingDetailsState();
}

class _HkUpcomingDetailsState extends State<HkUpcomingDetails> {
  BannerAd? _bannerAd;
  bool _isBannerAdLoaded = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAdaptiveBanner(); // Now calling it in didChangeDependencies
  }

  Future<void> _loadAdaptiveBanner() async {
    // Get the current screen width and use it for adaptive ad size
    final AnchoredAdaptiveBannerAdSize? adaptiveBannerSize =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
          MediaQuery.of(context).size.width.toInt(),
        );

    if (adaptiveBannerSize != null) {
      _bannerAd = BannerAd(
        adUnitId: adsUnits.BannerAd,
        size: adaptiveBannerSize, // Use the adaptive size
        request: AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (Ad ad) {
            if (mounted) {
              setState(() {
                _isBannerAdLoaded = true;
              });
            }
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            print('BannerAd failed to load: $error');
            ad.dispose();
          },
        ),
      )..load();
    } else {
      print('Failed to get adaptive banner size');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: primary,

      appBar: AppBar(
        title: Text(
          widget.leagueName,
          style: TextStyle(color: white, fontSize: 16),
        ),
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
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),

      // MAIN CONTENT
      body: ListView.builder(
        itemCount: widget.leagueTips.length,
        itemBuilder: (context, index) {
          final tip = widget.leagueTips[index];
          return Padding(
            padding: const EdgeInsets.all(8.0),
            child: getPredictionTips(context, tip, 'hockey.png'),
          );
        },
      ),

      // ✅ BANNER AT BOTTOM
      bottomNavigationBar: _isBannerAdLoaded
          ? Container(
              height: _bannerAd!.size.height.toDouble(),
              width: double.infinity,
              color: Colors.transparent,
              child: AdWidget(ad: _bannerAd!),
            )
          : const SizedBox.shrink(),
    );
  }
}

String formatDate(String rawDate) {
  try {
    final parsedDate = DateFormat("yyyy-MM-dd").parse(rawDate);
    final now = DateTime.now();

    // Otherwise format as: 5 Oct 2025
    return DateFormat("d MMM").format(parsedDate);
  } catch (e) {
    return rawDate; // fallback if parsing fails
  }
}
