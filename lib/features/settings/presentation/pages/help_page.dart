import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:homehq/features/onboarding_tour/services/tour_service.dart';

class HelpTopic {
  final String category;
  final String question;
  final String answer;
  final IconData icon;

  const HelpTopic({
    required this.category,
    required this.question,
    required this.answer,
    required this.icon,
  });
}

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Smart Budget',
    'Spaces',
    'Expenses & Receipts',
    'Settlements',
    'Chores',
    'Friends',
    'Account & Security',
  ];

  static const List<HelpTopic> _allTopics = [
    // --- SMART BUDGET & FINANCIAL PLANNING ---
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.account_balance_wallet_rounded,
      question: 'What is Smart Budget and how is my daily allowance calculated?',
      answer:
          'The Smart Budget ensures your money lasts smoothly through the end of the month without unexpected shortfalls.\n\n'
          '• Daily Safe-to-Spend: SettleSmart takes your monthly target, deducts your Fixed Bills and savings commitments upfront, and divides the remaining discretionary money by the exact number of days left in the month.\n'
          '• Dynamic Auto-Adjustment: If you spend less today, your daily allowance increases for the rest of the month. If you overspend, it gently recalibrates so you stay on course.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.receipt_long_rounded,
      question: 'How do Fixed Bills & Inflexible Commitments work?',
      answer:
          'Fixed Bills are recurring, non-negotiable expenses like rent, car insurance, loan payments, and subscriptions.\n\n'
          '1. Open the Budget Hub from your Smart Budget card on the Dashboard.\n'
          '2. Tap "Fixed Bills" to catalog all your monthly commitments.\n'
          '3. SettleSmart earmarks this money automatically so it is never counted in your daily safe spending allowance.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.pie_chart_rounded,
      question: 'How do Category Budgets work?',
      answer:
          'Category Budgets allow you to allocate maximum monthly spending limits for specific lifestyle areas (e.g., Groceries, Dining, Entertainment, Shopping).\n\n'
          '• Visual Health Bars: Green indicates healthy spending pace, amber warns you when reaching 80%, and rose alerts you when the limit is reached.\n'
          '• Tap "Category Budgets" in the Budget Hub to customize caps anytime.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.savings_rounded,
      question: 'What is the Asset Vault and how do I track my wealth?',
      answer:
          'The Asset Vault is your personal balance sheet inside SettleSmart:\n\n'
          '• Track All Wealth: Catalog savings accounts, retirement funds, physical assets, vehicles, luxury items, and real estate.\n'
          '• Net Worth Calculation: The vault aggregates liquid vs. illiquid assets and calculates total portfolio valuation over time.\n'
          '• Tap "Asset Vault" inside the Budget Hub to inspect asset records or add new items.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.psychology_rounded,
      question: 'How does the Gemini AI Financial Advisor work?',
      answer:
          'Powered by Google Gemini AI, the AI Insights advisor analyzes your real transaction patterns, velocity, and category distribution.\n\n'
          '• Executive Insights: Receive personalized tips on subscription leakage, dining frequency, and actionable suggestions to maximize monthly savings.\n'
          '• Tap "AI Insights" inside the Budget Hub to generate a real-time financial assessment.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.upload_file_rounded,
      question: 'How do I import bank statements (CSV or PDF)?',
      answer:
          'You can batch-import bank transactions in seconds without manual entry:\n\n'
          '1. In the Budget Hub, tap "Import Statement".\n'
          '2. Upload your bank\'s CSV or PDF statement file.\n'
          '3. The smart parser automatically extracts merchant names, dates, amounts, and assigns categories.\n'
          '4. Preview the transactions and tap "Confirm Import" to sync them directly into your budget.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.flag_rounded,
      question: 'How do Savings Goals and Auto-Vaulting work?',
      answer:
          'Set ambitious financial milestones (e.g., Emergency Fund, Vacation, New Tech) with dedicated deadlines and monthly contribution targets. SettleSmart tracks your progress towards 100% completion.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.query_stats_rounded,
      question: 'How do I view past months\' expenses, trends, and rollovers?',
      answer:
          'Your historical data is fully preserved and accessible anytime:\n\n'
          '• Analytics (View All): Tap "View All" on the Analytics section to inspect individual stacked pace graphs, 6-month historical spending curves, and category breakdown charts.\n'
          '• My Expenses (View All): Tap "View All" in the My Expenses card to browse month-by-month archives, complete transaction receipts, and rollover balances.',
    ),
    HelpTopic(
      category: 'Smart Budget',
      icon: Icons.currency_exchange_rounded,
      question: 'How does Multi-Currency & Live Exchange work?',
      answer:
          'SettleSmart includes a real-time live currency converter supporting global currencies. Open the Currency Converter tool from Settings or Quick Actions to convert amounts instantly with updated market rates. You can also customize your default currency in Space Settings.',
    ),

    // --- SPACES (HOUSEHOLDS & GROUPS) ---
    HelpTopic(
      category: 'Spaces',
      icon: Icons.home_work_rounded,
      question: 'What is a Space and how does it work?',
      answer:
          'A Space is an isolated workspace for managing finances and household tasks:\n\n'
          '• Personal Space: Your private sanctuary for personal budgeting, individual expenses, and private asset tracking. No other users can ever view your Personal Space.\n'
          '• Shared Spaces: Collaborative environments for roommates, couples, families, or group trips where expenses, chores, and settlements are shared together.',
    ),
    HelpTopic(
      category: 'Spaces',
      icon: Icons.swap_horiz_rounded,
      question: 'How do I switch between my Spaces?',
      answer:
          'Tap the Space Name Pill centered at the top of your Dashboard, Expenses, or Chores screen. A quick-switch sheet will appear, allowing you to seamlessly hop between your Personal Space and all shared households.',
    ),
    HelpTopic(
      category: 'Spaces',
      icon: Icons.person_add_rounded,
      question: 'How do I invite members to my Space?',
      answer:
          '1. Switch to your Shared Space.\n'
          '2. Tap the Space Settings gear icon at the top right of the Space Switcher.\n'
          '3. Share your unique 6-digit Invite Code, or tap "Invite Friend" to add anyone directly from your SettleSmart friends list.',
    ),
    HelpTopic(
      category: 'Spaces',
      icon: Icons.vpn_key_rounded,
      question: 'How do I join an existing Space?',
      answer:
          'Tap the Space Name Pill on your Dashboard, tap "+ Create or Join Space", select "Join Existing Space", and enter the 6-digit Invite Code provided by your space admin.',
    ),
    HelpTopic(
      category: 'Spaces',
      icon: Icons.forum_rounded,
      question: 'What is Space Chat and how does it work?',
      answer:
          'Every Shared Space has a dedicated WhatsApp-style group chat:\n\n'
          '• Instant Messaging: Chat with roommates in real-time with 0ms local perceived latency.\n'
          '• Delivery & Read Receipts: Single grey tick (sent), double grey tick (delivered), and double blue tick (seen by all members).\n'
          '• Access: Go to the Friends tab, switch to the "Space Groups" toggle, and tap your Space.',
    ),
    HelpTopic(
      category: 'Spaces',
      icon: Icons.admin_panel_settings_rounded,
      question: 'What permissions do Space Admins have?',
      answer:
          'The creator of a Shared Space is the Space Admin. Admins can rename the Space (up to 25 characters), change default currency, remove participants, reset invite codes, and manage space-wide settings.',
    ),

    // --- EXPENSES & SMART RECEIPT SCANNING ---
    HelpTopic(
      category: 'Expenses & Receipts',
      icon: Icons.add_circle_outline_rounded,
      question: 'How do I record and categorize an expense?',
      answer:
          'Tap the floating green "+" button on the Dashboard or in the Expenses tab. Enter the amount, select an expense category (Groceries, Dining, Rent, Utilities, etc.), add an optional merchant title, and choose whether it is paid by you alone or shared with space members.',
    ),
    HelpTopic(
      category: 'Expenses & Receipts',
      icon: Icons.document_scanner_rounded,
      question: 'How does AI Receipt Scanning work?',
      answer:
          'Tap "Scan Receipt" when adding an expense. Snap a photo of any printed receipt or upload an image from your gallery. SettleSmart\'s vision AI automatically detects:\n\n'
          '• Merchant or Store Name\n'
          '• Transaction Date\n'
          '• Individual line items & itemized prices\n'
          '• Sales tax, tips, and total bill amount\n\n'
          'Everything is loaded into the luxury Review Receipt screen for quick confirmation.',
    ),
    HelpTopic(
      category: 'Expenses & Receipts',
      icon: Icons.checklist_rounded,
      question: 'Can I itemize and assign individual receipt items to specific people?',
      answer:
          'Yes! In the Review Receipt screen, you can inspect each line item. Tap on any item to assign it directly to specific members (e.g. Alice ordered pasta, Bob ordered steak). Sales tax and tips are distributed proportionately among members automatically.',
    ),
    HelpTopic(
      category: 'Expenses & Receipts',
      icon: Icons.call_split_rounded,
      question: 'What split methods are supported?',
      answer:
          'When adding an expense in a Shared Space, you can split by:\n\n'
          '• Split Equally: Divides the total cost equally among all selected space members.\n'
          '• Exact Amounts: Specify custom dollar amounts for each person.\n'
          '• By Percentage: Allocate custom percentage shares totaling 100%.\n'
          '• By Item: Assign specific line items to specific people.',
    ),
    HelpTopic(
      category: 'Expenses & Receipts',
      icon: Icons.cloud_off_rounded,
      question: 'Can I track expenses offline without internet?',
      answer:
          'Yes, 100%! SettleSmart features an offline Outbox queue. When you have no signal or airplane mode is active, you can record expenses, split bills, and review budgets normally. As soon as connectivity returns, your offline queue automatically synchronizes in the background.',
    ),
    HelpTopic(
      category: 'Expenses & Receipts',
      icon: Icons.calendar_month_rounded,
      question: 'What is the Daily Spending Calendar & Pace Chart?',
      answer:
          'Located on your Dashboard, the calendar displays your daily spending pace with intuitive color indicators:\n\n'
          '• Green 🟢: Frugal day, well below your safe daily allowance.\n'
          '• Amber 🟡: Moderate spending day near your daily threshold.\n'
          '• Rose 🔴: High spending day exceeding the target pace.',
    ),

    // --- SETTLEMENTS & BALANCES ---
    HelpTopic(
      category: 'Settlements',
      icon: Icons.balance_rounded,
      question: 'What is "Who Owes Who" and how does debt simplification work?',
      answer:
          'SettleSmart uses an optimized debt simplification graph algorithm. Instead of multiple roommates paying numerous small debts back and forth, the algorithm simplifies and consolidates balances into the minimum possible number of direct settlements.',
    ),
    HelpTopic(
      category: 'Settlements',
      icon: Icons.check_circle_rounded,
      question: 'How do I settle up with someone?',
      answer:
          '1. In the "Who Owes Who" section on the Dashboard or in Friend Details, tap "Settle Up".\n'
          '2. Enter the settlement amount (full or partial).\n'
          '3. Tap "Record Settlement". Both parties\' balances will update immediately with 0ms latency, and a permanent settlement receipt is logged.',
    ),

    // --- CHORES & TASKS ---
    HelpTopic(
      category: 'Chores',
      icon: Icons.cleaning_services_rounded,
      question: 'How do I create and assign household chores?',
      answer:
          'Navigate to the Chores tab and tap "+". Enter the chore title, due date, and select who is responsible. You can assign it to a specific member or select "Anyone / All Members" for shared group accountability.',
    ),
    HelpTopic(
      category: 'Chores',
      icon: Icons.replay_rounded,
      question: 'Can I set recurring chores and reminder notifications?',
      answer:
          'Yes! Turn on the "Recurring Chore" toggle and choose the frequency (Daily, Weekly, Monthly, or Custom). SettleSmart automatically reschedules the chore upon completion and sends push notifications before the task is due.',
    ),
    HelpTopic(
      category: 'Chores',
      icon: Icons.task_alt_rounded,
      question: 'Where do completed chores go?',
      answer:
          'In the Chores tab, tap the "Done" tab at the top. Completed tasks are organized chronologically by week and month so your household has full visibility into completed chores.',
    ),

    // --- FRIENDS & SOCIAL ---
    HelpTopic(
      category: 'Friends',
      icon: Icons.group_add_rounded,
      question: 'How do I add friends on SettleSmart?',
      answer:
          'Navigate to the Friends tab and tap "Add Friend". You have 3 easy options:\n\n'
          '1. Search by Tag: Enter your friend\'s unique 6-digit SettleSmart Tag.\n'
          '2. In-Person QR Code: Tap the QR icon to scan your friend\'s QR code in person or show your own.\n'
          '3. Share Link: Send your personal invite link via WhatsApp, SMS, or any messaging app.',
    ),
    HelpTopic(
      category: 'Friends',
      icon: Icons.view_sidebar_rounded,
      question: 'What is the difference between Friends and Space Groups?',
      answer:
          'The "Friends" tab shows your 1-on-1 friend connections, direct net balances, and individual shared bills. The "Space Groups" toggle displays all group households you belong to, with one-tap access to your group chats.',
    ),

    // --- ACCOUNT & SECURITY ---
    HelpTopic(
      category: 'Account & Security',
      icon: Icons.sell_rounded,
      question: 'Is SettleSmart free to use?',
      answer:
          'Every new user starts with a 7-day free trial! After that, SettleSmart offers a special introductory promotion of \$1.49/month (less than a cup of coffee!) for your first 3 months, then \$4.99/month thereafter — or save 33% with our Annual plan at \$39.99/year.\n\n'
          '• Full Feature Access: Unlocks AI receipt scanning, smart daily safe-to-spend budgeting, automated debt simplification, multi-space management, real-time group chat, and cloud backup.\n'
          '• Cancel Anytime: You can manage or cancel your subscription at any time with zero hassle directly through Google Play or the Apple App Store.',
    ),
    HelpTopic(
      category: 'Account & Security',
      icon: Icons.no_accounts_rounded,
      question: 'What is Guest Mode and should I create an account?',
      answer:
          'Guest mode allows you to try out all local tracking features immediately without signing up. However, creating an account unlocks automatic cloud backup, multi-device synchronization, real-time shared spaces, group chat, and collaborative settlements.',
    ),
    HelpTopic(
      category: 'Account & Security',
      icon: Icons.explore_rounded,
      question: 'How do I restart the interactive guided tours?',
      answer:
          'Go to Settings:\n\n'
          '• Tap "Tour App" to restart the complete end-to-end guided walkthrough of the app interface.\n'
          '• Tap "Tour Smart Budget" to restart the dedicated tour of budget pacing, asset vaults, analytics, and bills.',
    ),
    HelpTopic(
      category: 'Account & Security',
      icon: Icons.dark_mode_rounded,
      question: 'How do I switch between Dark and Light mode?',
      answer:
          'In Settings, tap the Theme Switcher. SettleSmart features buttery-smooth switching between high-contrast Pearl Light Mode and deep Obsidian Slate Dark Mode (#0A0F12).',
    ),
    HelpTopic(
      category: 'Account & Security',
      icon: Icons.security_rounded,
      question: 'How is my private financial data protected?',
      answer:
          'All communication is secured with bank-grade SSL/TLS encryption. Cloud data is isolated using PostgreSQL Row-Level Security (RLS) policies. Your Personal Space, private expenses, and asset valuations are strictly confidential and can never be seen by other space members.',
    ),
    HelpTopic(
      category: 'Account & Security',
      icon: Icons.support_agent_rounded,
      question: 'How do I contact customer support or report an issue?',
      answer:
          'You can contact our dedicated support team directly via email at settlesmart.app@gmail.com.\n\n'
          '• Feedback & Suggestions: We actively incorporate user feature requests into our releases.\n'
          '• Issue Resolution: Include details or screenshots of any issue so our engineering team can swiftly assist you.\n'
          '• Tap the "Email Support" button at the bottom of this page to compose a message instantly.',
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<HelpTopic> get _filteredTopics {
    final query = _searchController.text.trim().toLowerCase();
    return _allTopics.where((topic) {
      final matchesCategory = _selectedCategory == 'All' || topic.category == _selectedCategory;
      if (!matchesCategory) return false;
      if (query.isEmpty) return true;
      return topic.question.toLowerCase().contains(query) ||
          topic.answer.toLowerCase().contains(query) ||
          topic.category.toLowerCase().contains(query);
    }).toList();
  }

  void _handleContactSupport() async {
    const email = 'settlesmart.app@gmail.com';
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: {
        'subject': 'SettleSmart Help & Support Request',
      },
    );

    try {
      if (await canLaunchUrl(emailLaunchUri)) {
        await launchUrl(emailLaunchUri);
      } else {
        await Clipboard.setData(const ClipboardData(text: email));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Support email copied to clipboard: settlesmart.app@gmail.com'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: email));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Support email copied to clipboard: settlesmart.app@gmail.com'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _launchAppTour() {
    HapticFeedback.lightImpact();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TourService.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topics = _filteredTopics;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0F12) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? const Color(0xFF161F28) : Colors.white,
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back_rounded,
                  size: 19,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
                onPressed: () => Navigator.of(context).pop(),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
        title: Text(
          'Help & Support',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
        children: [
          // Luxury Hero Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)]
                    : const [Color(0xFF065F46), Color(0xFF047857), Color(0xFF059669)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.20),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.25 : 0.20),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1.0,
                        ),
                      ),
                      child: const Icon(
                        Icons.auto_stories_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Knowledge Hub',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Answers, guides & feature tutorials',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Search Input inside Hero Card
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search guides, features, terms...',
                      hintStyle: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w400,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF059669),
                        size: 22,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF64748B)),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Horizontal Category Filter Pills
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;

                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedCategory = cat);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? const LinearGradient(
                              colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF059669)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: isSelected
                          ? null
                          : (isDark ? const Color(0xFF161F28) : Colors.white),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.25)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : const Color(0xFFE2E8F0)),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isSelected
                              ? const Color(0xFF10B981).withValues(alpha: 0.22)
                              : Colors.black.withValues(alpha: isDark ? 0.15 : 0.03),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),

          // Topic Count Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _selectedCategory == 'All' ? 'All Guides & FAQ' : '$_selectedCategory Guides',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.2,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${topics.length} articles',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Empty state if search has no results
          if (topics.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161F28) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.search_off_rounded,
                    size: 44,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No results for "${_searchController.text}"',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Try another keyword or browse our category topics above.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // List of Accordion Cards
            ...topics.map((topic) => _buildLuxuryHelpCard(topic, isDark)),
          ],

          const SizedBox(height: 24),

          // Bottom Quick Help & Contact Cards
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161F28) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.035),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: Color(0xFF10B981),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Still have questions?',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Our support team is ready to help 24/7',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF047857),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _handleContactSupport,
                        icon: const Icon(Icons.mail_outline_rounded, size: 18),
                        label: const Text(
                          'Email Support',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
                          side: BorderSide(
                            color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _launchAppTour,
                        icon: const Icon(Icons.explore_outlined, size: 18),
                        label: const Text(
                          'Take Tour',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLuxuryHelpCard(HelpTopic topic, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.035),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: isDark ? const Color(0xFF161F28) : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
            width: 1.0,
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                ),
              ),
              child: Icon(
                topic.icon,
                size: 20,
                color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
              ),
            ),
            title: Text(
              topic.question,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.15,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
                height: 1.3,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                topic.category.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: isDark ? const Color(0xFF10B981) : const Color(0xFF047857),
                ),
              ),
            ),
            iconColor: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
            collapsedIconColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A).withValues(alpha: 0.6)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
                  ),
                ),
                child: Text(
                  topic.answer,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
