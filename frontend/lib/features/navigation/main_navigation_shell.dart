import 'package:flutter/material.dart';
import '../../core/theme/duo_theme.dart';
import '../consent_sync/duo_gamified_hub_screen.dart';
import '../directory/directory_search_screen.dart';
import '../quests/daily_quests_and_journal_screen.dart';
import '../scripts/script_suggester_screen.dart';
import '../onboarding/onboarding_swipe_screen.dart';

class MainNavigationShell extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;

  const MainNavigationShell({
    super.key,
    this.apiBaseUrl = 'http://localhost:8000',
    this.userId = 'sales_alfan',
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      DuoGamifiedHubScreen(apiBaseUrl: widget.apiBaseUrl, userId: widget.userId),
      DirectorySearchScreen(apiBaseUrl: widget.apiBaseUrl, userId: widget.userId),
      DailyQuestsAndJournalScreen(apiBaseUrl: widget.apiBaseUrl, userId: widget.userId),
      ScriptSuggesterScreen(apiBaseUrl: widget.apiBaseUrl),
      _QuickSettingsAndOnboardingLauncher(apiBaseUrl: widget.apiBaseUrl, userId: widget.userId),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: DuoPalette.swanGray, width: 2)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          backgroundColor: DuoPalette.snowWhite,
          indicatorColor: DuoPalette.featherGreen.withOpacity(0.18),
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: DuoPalette.featherGreen),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.tag_rounded),
              selectedIcon: Icon(Icons.tag_rounded, color: DuoPalette.macawBlue),
              label: 'Cari #Tag',
            ),
            NavigationDestination(
              icon: Icon(Icons.flag_outlined),
              selectedIcon: Icon(Icons.flag_rounded, color: DuoPalette.foxOrange),
              label: 'Quests',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome_rounded, color: DuoPalette.beetlePurple),
              label: 'Script AI',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded, color: DuoPalette.macawBlue),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSettingsAndOnboardingLauncher extends StatelessWidget {
  final String apiBaseUrl;
  final String userId;

  const _QuickSettingsAndOnboardingLauncher({
    required this.apiBaseUrl,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Connected Wellness & Profil")),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DuoCard(
            borderColor: DuoPalette.macawBlue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Atur Ulang Wellness & Swipe Card",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: DuoPalette.eelDark),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Buka kembali 4-slide swipe onboarding untuk memperbarui data pekerjaan, target ICP, atau sinkronisasi kontak.",
                  style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
                ),
                const SizedBox(height: 16),
                Duo3DButton(
                  label: "Buka Swipe Onboarding",
                  icon: Icons.swipe_left_rounded,
                  color: DuoPalette.macawBlue,
                  shadowColor: DuoPalette.macawBlueShadow,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OnboardingSwipeScreen(apiBaseUrl: apiBaseUrl, userId: userId),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


