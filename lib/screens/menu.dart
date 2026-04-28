import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:onewinner/color/colors.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  Future<bool> checkConnectivity(BuildContext context) async {
    var connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult != ConnectivityResult.none;
  }

  @override
  Widget build(BuildContext context) {
    final List<_HelpOption> helpOptions = [
      _HelpOption(
        icon: Icons.star,
        label: 'Rate Us 5 Stars',
        iconColor: Colors.amber,
        onTap: () => _rateApp2(),
      ),
      _HelpOption(
        icon: Icons.facebook,
        label: 'Facebook',
        iconColor: const Color(0xFF1877F2),
        onTap: () async {
          final url = Uri.parse(
            'https://www.facebook.com/kingsbettingtipspage',
          );
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
          }
        },
      ),
      _HelpOption(
        icon: Icons.camera_alt,
        label: 'Instagram',
        iconColor: const Color(0xFFE4405F),
        onTap: () async {
          final url = Uri.parse('https://www.instagram.com/kingsbettingtips');
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
          }
        },
      ),
      _HelpOption(
        icon: Icons.support_agent,
        label: 'Contact Support',
        iconColor: Colors.blueAccent,
        onTap: () {
          final url = Uri.parse('mailto:mail.kingsbettingtips@gmail.com');
          launchUrl(url);
        },
      ),
      _HelpOption(
        icon: Icons.description,
        label: 'Terms and Conditions',
        iconColor: Colors.white70,
        onTap: () async {
          final url = Uri.parse(
            'https://bettingtipsnet.com/ios/bookings/legal/terms.php',
          );
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
          }
        },
      ),
      _HelpOption(
        icon: Icons.privacy_tip,
        label: 'Privacy Policy',
        iconColor: Colors.white70,
        onTap: () async {
          final url = Uri.parse(
            'https://bettingtipsnet.com/ios/bookings/legal/policy.php',
          );
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
          }
        },
      ),
    ];

    return Scaffold(
      backgroundColor: primary,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,

        title: const Text(
          'Menu',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: helpOptions.length,
        itemBuilder: (context, index) {
          final option = helpOptions[index];
          return Card(
            color: primary,
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.white.withOpacity(0.08), width: 1),
            ),
            child: ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: option.iconColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(option.icon, color: option.iconColor, size: 20),
              ),
              title: Text(
                option.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              trailing: const Icon(
                Icons.arrow_forward_ios,
                size: 14,
                color: Colors.white38,
              ),
              onTap: option.onTap,
            ),
          );
        },
      ),
    );
  }
}

class _HelpOption {
  final IconData icon;
  final String label;
  final Color iconColor;
  final VoidCallback onTap;

  _HelpOption({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.onTap,
  });
}

Future<void> _rateApp2() async {
  final InAppReview inAppReview = InAppReview.instance;
  inAppReview.openStoreListing(appStoreId: '6755532515');
}
