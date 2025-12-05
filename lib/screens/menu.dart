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
        label: 'Support by rating us 5Stars',
        trailingIcon: Icons.arrow_forward_ios,
        onTap: () {
          _rateApp2();
        },
      ),
      _HelpOption(
        icon: Icons.facebook,
        label: 'Facebook',
        trailingIcon: Icons.arrow_forward_ios,
        onTap: () async {
          final url = Uri.parse(
            'https://www.facebook.com/kingsbettingtipspage',
          );
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            launchUrl(url);
          }
        },
      ),
      _HelpOption(
        icon: Icons.camera_alt,
        label: 'Instagram',
        trailingIcon: Icons.arrow_forward_ios,
        onTap: () async {
          final url = Uri.parse('https://www.instagram.com/kingsbettingtips');
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            launchUrl(url);
          }
        },
      ),
      // _HelpOption(
      //   icon: Icons.alternate_email,
      //   label: 'Twitter',
      //   trailingIcon: Icons.arrow_forward_ios,
      //   onTap: () async {
      //     final url = Uri.parse('https://x.com/kbttips?mx=2');
      //     if (await checkConnectivity(context) && await canLaunchUrl(url)) {
      //       launchUrl(url);
      //     }
      //   },
      // ),
      // _HelpOption(
      //   icon: Icons.send,
      //   label: 'Telegram',
      //   trailingIcon: Icons.arrow_forward_ios,
      //   onTap: () async {
      //     final url = Uri.parse('https://t.me/+EQVAXh9ctNgwZDJk');
      //     if (await checkConnectivity(context) && await canLaunchUrl(url)) {
      //       launchUrl(url);
      //     }
      //   },
      // ),
      _HelpOption(
        icon: Icons.support_agent,
        label: 'Contact Support',
        trailingIcon: Icons.arrow_forward_ios,
        onTap: () {
          final url = Uri.parse('mailto:mail.kingsbettingtips@gmail.com');
          launchUrl(url);
        },
      ),
      _HelpOption(
        icon: Icons.description,
        label: 'Terms and Conditions',
        trailingIcon: Icons.arrow_forward_ios,
        onTap: () async {
          final url = Uri.parse(
            'https://bettingtipsnet.com/ios/bookings/legal/terms.php',
          );
          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            launchUrl(url);
          }
        },
      ),
      _HelpOption(
        icon: Icons.privacy_tip,
        label: 'Privacy Policy',
        trailingIcon: Icons.arrow_forward_ios,
        onTap: () async {
          final url = Uri.parse(
            'https://bettingtipsnet.com/ios/bookings/legal/policy.php',
          );

          if (await checkConnectivity(context) && await canLaunchUrl(url)) {
            launchUrl(url);
          }
        },
      ),
    ];

    return Scaffold(
      backgroundColor: primary,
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
        title: const Text(
          "Menu",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: ListView.builder(
          itemCount: helpOptions.length,
          itemBuilder: (context, index) {
            final option = helpOptions[index];
            return Padding(
              padding: const EdgeInsets.all(4.0),
              child: Container(
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: primary_100),
                ),
                child: ListTile(
                  leading: Icon(option.icon, color: secondary),
                  title: Text(
                    option.label,
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Icon(
                      option.trailingIcon,
                      size: 16,
                      color: white_100,
                    ),
                  ),
                  onTap: option.onTap,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HelpOption {
  final IconData icon;
  final String label;
  final IconData trailingIcon;
  final VoidCallback onTap;

  _HelpOption({
    required this.icon,
    required this.label,
    required this.trailingIcon,
    required this.onTap,
  });
}

Future<void> _rateApp2() async {
  final InAppReview inAppReview = InAppReview.instance;

  // Redirect to the App Store if in-app review is not available
  inAppReview.openStoreListing(appStoreId: '6755532515');
}
