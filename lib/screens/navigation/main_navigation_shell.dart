import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/account_mode.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lender_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/favourites_provider.dart';
import '../common/module_placeholder_screen.dart';
import '../lender/lender_registration_screen.dart';
import '../lender/lender_storefront_screen.dart';
import '../marketplace/customer_home_screen.dart';
import '../marketplace/explore_screen.dart';
import '../profile/customer_profile_screen.dart';
import '../profile/style_questionnaire_screen.dart';

/// Persistent Customer / Lender navigation shell.
/// Enforces that Lender mode is only accessible when `lenderEnabled == true`.
class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _customerIndex = 4; // Start on Profile in Module 2 or Home (0).
  int _lenderIndex = 4;
  String? _loadedUid;
  bool _checkedPendingLender = false;

  @override
  void initState() {
    super.initState();
    _customerIndex = 0;
    _lenderIndex = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthProvider>();
    final uid = auth.firebaseUser?.uid;

    if (uid != null && uid != _loadedUid && auth.firebaseReady) {
      _loadedUid = uid;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ProfileProvider>().loadAll(uid);
        context.read<FavouritesProvider>().load();
        if (auth.userProfile?.lenderEnabled == true) {
          context.read<LenderProvider>().loadLenderData(uid);
        }
      });
    }

    if (!_checkedPendingLender && auth.pendingLenderOnboarding) {
      _checkedPendingLender = true;
      auth.consumePendingLenderOnboarding();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const LenderRegistrationScreen(),
          ),
        );
      });
    } else if (!_checkedPendingLender && auth.pendingStyleQuestionnaire) {
      _checkedPendingLender = true;
      auth.consumePendingStyleQuestionnaire();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const StyleQuestionnaireScreen(
              isPostRegistration: true,
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.userProfile;
    final isLenderMode = (profile?.lenderEnabled ?? false) &&
        profile?.activeMode == AccountMode.lender;

    if (isLenderMode) {
      final lenderPages = <Widget>[
        const ModulePlaceholderScreen(
          eyebrow: 'M E H R U  /  L E N D E R   S T U D I O',
          title: 'Lender Studio',
          description:
              'Studio analytics, inventory overview, and Mehr (your Lender AI Agent) will arrive here in Modules 5 & 10.',
          icon: Icons.dashboard_outlined,
        ),
        const ModulePlaceholderScreen(
          eyebrow: 'M E H R U  /  I N V E N T O R Y',
          title: 'Listings',
          description:
              'Upload real outfit photos, measurements, cleaning buffers, and availability calendars in Module 5.',
          icon: Icons.checkroom_outlined,
        ),
        const ModulePlaceholderScreen(
          eyebrow: 'M E H R U  /  B O O K I N G S',
          title: 'Rentals',
          description:
              'Manage booking requests, security deposits, and in-person handovers in Modules 6 & 7.',
          icon: Icons.event_note_outlined,
        ),
        const ModulePlaceholderScreen(
          eyebrow: 'M E H R U  /  I N B O X',
          title: 'Chats',
          description:
              'Real-time messaging with customers about fit and collection will be enabled in Module 8.',
          icon: Icons.chat_bubble_outline_rounded,
        ),
        const LenderStorefrontScreen(),
      ];

      return Scaffold(
        body: IndexedStack(index: _lenderIndex, children: lenderPages),
        bottomNavigationBar: _MehruBottomNav(
          currentIndex: _lenderIndex,
          onTap: (i) => setState(() => _lenderIndex = i),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard_rounded),
              label: 'Studio',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.checkroom_outlined),
              activeIcon: Icon(Icons.checkroom_rounded),
              label: 'Listings',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.event_note_outlined),
              activeIcon: Icon(Icons.event_note_rounded),
              label: 'Rentals',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              activeIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Chats',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.storefront_outlined),
              activeIcon: Icon(Icons.storefront_rounded),
              label: 'Profile',
            ),
          ],
        ),
      );
    }

    final customerPages = <Widget>[
      CustomerHomeScreen(
        onOpenExplore: (filter) {
          final profileProv = context.read<ProfileProvider>();
          context.read<MarketplaceProvider>()
            ..updatePersonalizationContext(
              stylePreferences: profileProv.stylePreferences,
              customerCity: profile?.city,
              standardSize: profileProv.measurements?.standardSize,
            )
            ..loadExplore(
              firebaseReady: auth.firebaseReady,
              newFilter: filter,
              uid: auth.firebaseUser?.uid,
            );
          setState(() => _customerIndex = 1);
        },
        onOpenProfile: () => setState(() => _customerIndex = 4),
      ),
      const ExploreScreen(),
      const ModulePlaceholderScreen(
        eyebrow: 'M E H R U   A I  /  S T Y L I S T',
        title: 'Meet Gul',
        description:
            'Gul will use your saved style preferences and measurements to recommend real available outfits in Module 9.',
        icon: Icons.auto_awesome_outlined,
      ),
      const ModulePlaceholderScreen(
        eyebrow: 'M E H R U  /  M E S S A G E S',
        title: 'Chats',
        description:
            'Message boutiques and outfit owners directly about fit and collection in Module 8.',
        icon: Icons.chat_bubble_outline_rounded,
      ),
      const CustomerProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _customerIndex, children: customerPages),
      bottomNavigationBar: _MehruBottomNav(
        currentIndex: _customerIndex,
        onTap: (i) => setState(() => _customerIndex = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore_rounded),
            label: 'Explore',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.auto_awesome_outlined),
            activeIcon: Icon(Icons.auto_awesome_rounded),
            label: 'Gul',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            activeIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chats',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _MehruBottomNav extends StatelessWidget {
  const _MehruBottomNav({
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<BottomNavigationBarItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: MehruColors.surface,
        border: Border(top: BorderSide(color: MehruColors.beige, width: 1)),
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        type: BottomNavigationBarType.fixed,
        backgroundColor: MehruColors.surface,
        elevation: 0,
        selectedItemColor: MehruColors.wine,
        unselectedItemColor: MehruColors.textMuted,
        selectedLabelStyle: MehruTypography.bodySmall(color: MehruColors.wine)
            .copyWith(fontWeight: FontWeight.w600, fontSize: 11),
        unselectedLabelStyle:
            MehruTypography.bodySmall(color: MehruColors.textMuted)
                .copyWith(fontSize: 11),
        items: items,
      ),
    );
  }
}
