import 'package:flutter/material.dart';

enum LegalPolicyType {
  privacy,
  terms,
  refund,
}

class LegalPolicyViewer {
  static void show(BuildContext context, LegalPolicyType type) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    String title;
    IconData icon;
    List<_PolicySection> sections;

    switch (type) {
      case LegalPolicyType.privacy:
        title = 'Privacy Policy';
        icon = Icons.privacy_tip_outlined;
        sections = _privacySections;
        break;
      case LegalPolicyType.terms:
        title = 'Terms of Service';
        icon = Icons.description_outlined;
        sections = _termsSections;
        break;
      case LegalPolicyType.refund:
        title = 'Refund Policy';
        icon = Icons.receipt_long_outlined;
        sections = _refundSections;
        break;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF131A22) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
                blurRadius: 24,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              // Drag handle
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF059669), Color(0xFF10B981)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Last updated: October 2026 • SettleSmart',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark ? Colors.white54 : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close policy',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 20),
              // Scrollable Content
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                  itemCount: sections.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 18),
                  itemBuilder: (context, index) {
                    final section = sections[index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.heading,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          section.body,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: isDark ? Colors.white70 : const Color(0xFF334155),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static void showPrivacy(BuildContext context) => show(context, LegalPolicyType.privacy);
  static void showTerms(BuildContext context) => show(context, LegalPolicyType.terms);
  static void showRefund(BuildContext context) => show(context, LegalPolicyType.refund);
}

class _PolicySection {
  final String heading;
  final String body;
  const _PolicySection(this.heading, this.body);
}

const List<_PolicySection> _privacySections = [
  _PolicySection(
    '1. Information We Collect',
    'We collect information you voluntarily provide: account info (name, email, profile photo), shared household records (expense titles, split amounts, categories, chores), and device tokens for Firebase push notifications. We do NOT collect credit card numbers, bank credentials, or wire transfer credentials.',
  ),
  _PolicySection(
    '2. How We Use Data',
    'Data is strictly used to authenticate your account, synchronize expenses and chores in real time across your household members, deliver instant push notifications, and compute personal budgeting analytics.',
  ),
  _PolicySection(
    '3. Third-Party Service Providers',
    'We partner with trusted enterprise providers: Supabase (encrypted database and authentication) and Google Firebase (push notification delivery). All data is transmitted over TLS/HTTPS encryption.',
  ),
  _PolicySection(
    '4. Your Rights & Data Deletion',
    'You have full control over your data. You can leave spaces or delete expense records at any time. You can permanently wipe your entire account and all associated data inside the app under Settings > Account Management > Delete Account, or by emailing settlesmart.app@gmail.com.',
  ),
  _PolicySection(
    '5. Children’s Privacy',
    'SettleSmart is intended for users aged 13 and older. We do not knowingly collect personal information from children under 13.',
  ),
  _PolicySection(
    '6. Contact Information',
    'Developer: Shahryar Akhtar\nWebsite: https://settle-smart.app\nSupport: settlesmart.app@gmail.com',
  ),
];

const List<_PolicySection> _termsSections = [
  _PolicySection(
    '1. Nature of the Service',
    'SettleSmart is an expense calculator, household organizer, and collaborative ledger. SettleSmart is NOT a bank, payment transmitter, or licensed financial advisor. The app does not hold or transfer real money; all real-world reimbursements are handled independently by users.',
  ),
  _PolicySection(
    '2. User Accounts',
    'You are responsible for maintaining the confidentiality of your login credentials and for all activities that occur under your account. You agree to provide accurate information.',
  ),
  _PolicySection(
    '3. Acceptable Use',
    'You agree not to use the App for fraudulent purposes, submit harassing or unlawful content in shared spaces, or attempt to reverse-engineer the application.',
  ),
  _PolicySection(
    '4. In-App Subscriptions',
    'Optional premium features (such as automated bank statement parsing) are billed through the Google Play Store or Apple App Store. Subscriptions renew automatically unless canceled at least 24 hours before the end of the billing cycle.',
  ),
  _PolicySection(
    '5. Limitation of Liability',
    'SettleSmart is provided on an "as is" basis without warranties. SettleSmart and its developers are not liable for user calculation mistakes, data entry errors, or third-party service interruptions.',
  ),
  _PolicySection(
    '6. Governing Law & Contact',
    'These terms are governed by applicable local and international commercial law. For support, contact settlesmart.app@gmail.com.',
  ),
];

const List<_PolicySection> _refundSections = [
  _PolicySection(
    '1. Store-Managed Billing',
    'All digital upgrades and subscriptions for SettleSmart Pro are billed through Google Play (Android) or Apple App Store (iOS). SettleSmart does not store or process payment card data.',
  ),
  _PolicySection(
    '2. Free Trials',
    'If you start a free trial, you will not be charged if you cancel at least 24 hours prior to the trial ending via your device\'s app store subscription settings.',
  ),
  _PolicySection(
    '3. How to Request a Refund',
    '• Android: Open Google Play Store > Profile > Payments & subscriptions > Budget & history > Select SettleSmart > Request a refund.\n• iOS: Visit reportaproblem.apple.com, sign in with your Apple ID, select "Request a refund", and choose SettleSmart.',
  ),
  _PolicySection(
    '4. Cancellation',
    'You can cancel your subscription at any time. You will continue to have full Pro access until your current billing period ends.',
  ),
  _PolicySection(
    '5. Questions?',
    'If you have questions about billing, contact us at settlesmart.app@gmail.com.',
  ),
];
