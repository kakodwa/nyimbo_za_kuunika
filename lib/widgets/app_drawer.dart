import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../providers/theme_provider.dart';
import '../providers/settings_provider.dart';
import '../services/analytics_service.dart';
import '../screens/auth_screen.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({Key? key}) : super(key: key);

  static const String airtelMoneyPhone = "0993344416";
  static const String mpambaPhone = "0882935706";
  static const String developerEmail = "ikpixels.py@gmail.com";

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Drawer(
      child: Column(
        children: [
          // Drawer Header with ZEC Branding & Colors
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.zecBlue, AppTheme.zecDarkBlue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            currentAccountPicture: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/logo.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.menu_book_rounded,
                    color: AppTheme.zecBlue,
                    size: 36,
                  ),
                ),
              ),
            ),
            accountName: const Text(
              'NYIMBO ZA KUUNIKA',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                letterSpacing: 0.5,
              ),
            ),
            accountEmail: const Text(
              'Zambezi Evangelical Church (Mitsidi Synod)',
              style: TextStyle(
                color: AppTheme.zecGold,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          // Drawer Navigation Options
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // --- SINGER ACCOUNT, MEMBERSHIP STATUS & DELETE ACCOUNT ---
                Consumer<SettingsProvider>(
                  builder: (context, settings, _) {
                    if (settings.isLoggedIn) {
                      return Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.account_circle, color: AppTheme.zecBlue),
                            title: Text(
                              settings.displayName ?? 'Signed In Singer',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: const Text('Tap to Sign Out'),
                            trailing: const Icon(Icons.logout, color: Colors.redAccent),
                            onTap: () async {
                              await settings.clearAuthSession();
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Signed out successfully.')),
                                );
                              }
                            },
                          ),
                          ListTile(
                            leading: Icon(
                              settings.isSubscribed ? Icons.verified_rounded : Icons.info_outline_rounded,
                              color: settings.isSubscribed ? Colors.green : Colors.grey,
                            ),
                            title: Text(
                              settings.isSubscribed
                                  ? 'Choir & Community Pass: Active'
                                  : 'Choir & Community Pass: Inactive',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: const Text('Tap to refresh membership status'),
                            trailing: const Icon(Icons.refresh, color: AppTheme.zecBlue),
                            onTap: () async {
                              await settings.refreshSubscriptionStatus();
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      settings.isSubscribed
                                          ? 'Choir & Community Pass is active.'
                                          : 'Membership status refreshed: Inactive.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.delete_forever_outlined, color: Colors.redAccent),
                            title: const Text(
                              'Delete Account',
                              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text('Permanently erase account & recordings'),
                            onTap: () {
                              Navigator.pop(context);
                              _confirmDeleteAccount(context, settings);
                            },
                          ),
                        ],
                      );
                    }
                    return ListTile(
                      leading: const Icon(Icons.login_rounded, color: AppTheme.zecBlue),
                      title: const Text(
                        'Sign In / Register',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text('Access your choir & community account'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AuthScreen()),
                        );
                      },
                    );
                  },
                ),
                const Divider(),

                ListTile(
                  leading: const Icon(Icons.info_outline, color: AppTheme.zecBlue),
                  title: const Text('About App'),
                  onTap: () {
                    Navigator.pop(context);
                    _showAboutDialog(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.volunteer_activism, color: AppTheme.zecGold),
                  title: const Text('Support Developer'),
                  subtitle: const Text('Help keep the app free'),
                  onTap: () {
                    Navigator.pop(context);
                    _showSupportDialog(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.feedback_outlined, color: AppTheme.zecBlue),
                  title: const Text('Send Feedback'),
                  subtitle: const Text('SMS / WhatsApp / Email'),
                  onTap: () {
                    Navigator.pop(context);
                    _showFeedbackDialog(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined, color: AppTheme.zecBlue),
                  title: const Text('Privacy Policy'),
                  onTap: () {
                    Navigator.pop(context);
                    _showPrivacyDialog(context);
                  },
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Dark Mode'),
                  secondary: Icon(
                    themeProvider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                    color: AppTheme.zecGold,
                  ),
                  value: themeProvider.isDarkMode,
                  onChanged: (bool value) {
                    themeProvider.toggleTheme(value);
                  },
                ),
              ],
            ),
          ),

          // Footer Branding
          Container(
            padding: const EdgeInsets.all(16.0),
            color: Theme.of(context).cardColor,
            width: double.infinity,
            child: const Column(
              children: [
                Text(
                  'IKpixels Invt.',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: AppTheme.zecBlue,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Developed by Isaac Kakodwa',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- DELETE ACCOUNT CONFIRMATION ---
  void _confirmDeleteAccount(BuildContext context, SettingsProvider settings) {
    bool isDeleting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
                SizedBox(width: 8),
                Text('Delete Account?', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: const Text(
              'This will permanently delete your singer profile, recordings, likes, and membership history. This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: isDeleting
                    ? null
                    : () async {
                        setDialogState(() => isDeleting = true);
                        try {
                          final res = await http.delete(
                            Uri.parse('${AnalyticsService.baseUrl}/api/auth/delete-account/'),
                            headers: {'Authorization': 'Token ${settings.authToken}'},
                          );
                          if (res.statusCode == 200 || res.statusCode == 204) {
                            await settings.clearAuthSession();
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Your account has been permanently deleted.')),
                              );
                            }
                          } else {
                            final data = jsonDecode(res.body);
                            throw Exception(data['error'] ?? 'Could not delete account');
                          }
                        } catch (e) {
                          setDialogState(() => isDeleting = false);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                child: isDeleting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Delete Forever', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- DIALOG 1: ABOUT APP ---
  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.asset(
                'assets/logo.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.church,
                  color: AppTheme.zecBlue,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'About Nyimbo za Kuunika',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Owner & Publisher:',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
              ),
              Text('Zambezi Evangelical Church (Mitsidi Synod)'),
              SizedBox(height: 12),
              Text(
                'Developer:',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
              ),
              Text('Isaac Kakodwa (Member of ZEC)'),
              Text('IKpixels Invt.'),
              SizedBox(height: 12),
              Text(
                'Mission:',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.zecBlue),
              ),
              Text(
                'This application was developed voluntarily as an act of service to assist members during church services, choir practices, and personal devotions.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // --- DIALOG 2: SUPPORT DEVELOPER ---
  void _showSupportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.volunteer_activism, color: AppTheme.zecGold),
            SizedBox(width: 8),
            Text('Support Developer', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'The written hymnbook is provided 100% free of charge to the church.',
              ),
              const SizedBox(height: 10),
              const Text(
                'Your support helps us to:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text('• Publish & renew the app on Google Play Store'),
              const Text('• Maintain audio hosting & server performance'),
              const Text('• Add new improvements & features'),
              const Text('• Keep the written hymnbook free for everyone'),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E7),
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                  border: Border.all(color: AppTheme.zecGold),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Send Support via Mobile Money:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.zecDarkBlue),
                    ),
                    SizedBox(height: 8),
                    SelectableText(
                      'Airtel Money: $airtelMoneyPhone',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.zecBlue),
                    ),
                    SizedBox(height: 4),
                    SelectableText(
                      'TNM Mpamba: $mpambaPhone',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.zecBlue),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Name: Isaac Kakodwa',
                      style: TextStyle(fontSize: 13, color: Colors.black87, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // --- DIALOG 3: SEND FEEDBACK ---
  void _showFeedbackDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.mail_outline, color: AppTheme.zecBlue),
            SizedBox(width: 8),
            Text('Contact & Feedback', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Have suggestions, corrections, or feedback? Feel free to reach out directly to the developer:'),
              SizedBox(height: 14),
              Text('Phone / WhatsApp / SMS:', style: TextStyle(fontWeight: FontWeight.bold)),
              SelectableText(
                'Airtel: $airtelMoneyPhone\nTNM: $mpambaPhone',
                style: TextStyle(fontSize: 15, color: AppTheme.zecBlue, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Text('Email:', style: TextStyle(fontWeight: FontWeight.bold)),
              SelectableText(
                developerEmail,
                style: TextStyle(fontSize: 15, color: AppTheme.zecBlue, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // --- DIALOG 4: PRIVACY POLICY ---
  void _showPrivacyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.privacy_tip, color: AppTheme.zecBlue),
            SizedBox(width: 8),
            Text('Privacy Policy', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '1. Offline Hymnbook:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Reading hymns, favorite hymns, and font preferences work 100% offline and are stored locally on your device.'),
              SizedBox(height: 10),
              Text(
                '2. Community Recordings & Accounts:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('If you create an account to record or listen to hymns, your chosen display name, congregation, username, and submitted voice recordings are stored securely and reviewed by moderators before public display.'),
              SizedBox(height: 10),
              Text(
                '3. Membership Status:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('We only store account membership validity dates to enable Choir & Community features.'),
              SizedBox(height: 10),
              Text(
                '4. Microphone Usage:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Microphone access is only requested when you explicitly tap Record to sing a hymn.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}