import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_logo.dart';
import '../../core/theme.dart';
import '../../core/theme_provider.dart';
import '../../core/token_service.dart';
import '../profile/profile_screen.dart';
import '../tokens/buy_tokens_screen.dart';
import '../admin/admin_screen.dart';
import 'create_listing_screen.dart';
import 'listing_card.dart';
import 'listing_detail_screen.dart';
import 'listings_repository.dart';

class ListingsScreen extends ConsumerStatefulWidget {
  const ListingsScreen({super.key});

  @override
  ConsumerState<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends ConsumerState<ListingsScreen> {
  String _activeTab = 'all';
  int _navIndex = 0;
  String _search = '';
  List<Map<String, dynamic>> _listings = [];
  bool _loading = true;
  bool _hasError = false;
  String _errorMessage = '';
  final _repo = ListingsRepository();
  int _tokenBalance = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadTokenBalance();
  }

  Future<void> _loadTokenBalance() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final balance = await TokenService().getBalance(userId);
      if (mounted) setState(() => _tokenBalance = balance);
    } catch (_) {}
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _hasError = false; _errorMessage = ''; });
    try {
      final data = await _repo.fetchListings(
          type: _activeTab == 'all' ? null : _activeTab);
      if (!mounted) return;
      setState(() { _listings = data; _loading = false; });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() { 
        _hasError = true; 
        _loading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_search.trim().isEmpty) return _listings;
    final q = _search.trim().toLowerCase();
    return _listings.where((l) =>
        (l['title'] ?? '').toString().toLowerCase().contains(q) ||
        (l['suburb'] ?? '').toString().toLowerCase().contains(q) ||
        (l['description'] ?? '').toString().toLowerCase().contains(q)).toList();
  }

  void _openDetail(Map<String, dynamic> listing) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ListingDetailScreen(listing: listing)));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeMode = ref.watch(themeModeProvider);
    final width = MediaQuery.of(context).size.width;
    final crossCount = width < 600 ? 1 : width < 1000 ? 2 : 3;
    final isGrid = crossCount > 1;

    return Scaffold(
      body: Column(
        children: [
          _Header(
            isDark: isDark, themeMode: themeMode, activeTab: _activeTab,
            tokenBalance: _tokenBalance,
            onTabChange: (t) { setState(() => _activeTab = t); _load(); },
            onSearch: (v) => setState(() => _search = v),
            onToggleTheme: () {
              ref.read(themeModeProvider.notifier).toggle();
            },
            onLogout: () async => await Supabase.instance.client.auth.signOut(),
            onAdminPanel: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AdminScreen())),
            onBuyTokens: () async {
              final newBal = await Navigator.of(context).push<int>(
                MaterialPageRoute(builder: (_) =>
                    BuyTokensScreen(currentBalance: _tokenBalance)));
              if (newBal != null && mounted) setState(() => _tokenBalance = newBal);
            },
          ),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(
                    color: isDark ? Colors.white : AppColors.tealDark))
                : _hasError
                    ? _ErrorView(onRetry: _load, isDark: isDark, errorMessage: _errorMessage)
                    : _filtered.isEmpty
                        ? _EmptyView(isDark: isDark, hasSearch: _search.isNotEmpty)
                        : RefreshIndicator(
                            onRefresh: _load,
                            color: isDark ? Colors.white : AppColors.tealDark,
                            child: isGrid
                                ? Align(
                                    alignment: Alignment.topCenter,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 1400),
                                      child: GridView.builder(
                                        padding: EdgeInsets.fromLTRB(
                                            width > 1000 ? 24 : 12, 10,
                                            width > 1000 ? 24 : 12, 100),
                                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: crossCount,
                                          crossAxisSpacing: 12,
                                          mainAxisSpacing: 12,
                                          mainAxisExtent: 400,
                                        ),
                                        itemCount: _filtered.length,
                                        itemBuilder: (_, i) => ListingCard(
                                            listing: _filtered[i],
                                            onTap: () => _openDetail(_filtered[i])),
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.only(top: 10, bottom: 100),
                                    itemCount: _filtered.length,
                                    itemBuilder: (_, i) => ListingCard(
                                        listing: _filtered[i],
                                        onTap: () => _openDetail(_filtered[i])),
                                  ),
                          ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: isDark ? Colors.white : AppColors.tealDark,
        foregroundColor: isDark ? Colors.black : Colors.white,
        onPressed: () async {
          final user = Supabase.instance.client.auth.currentUser;
          if (user == null) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please sign in to post a listing')));
            return;
          }
          final result = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const CreateListingScreen()));
          if (result == true && mounted) _load();
        },
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: _buildNavBar(isDark),
    );
  }

  Widget _buildNavBar(bool isDark) {
    return NavigationBar(
      backgroundColor: isDark ? const Color(0xFF111111) : Colors.white,
      selectedIndex: _navIndex,
      onDestinationSelected: (i) {
        if (i == 1 || i == 2) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Coming soon'), duration: Duration(seconds: 2)));
          return;
        }
        setState(() => _navIndex = i);
        if (i == 3) {
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const ProfileScreen()))
              .then((_) => setState(() => _navIndex = 0));
        }
      },
      indicatorColor: isDark
          ? Colors.white.withAlpha(20)
          : AppColors.tealDark.withAlpha(26),
      destinations: [
        NavigationDestination(
            icon: Icon(Icons.home_outlined, color: isDark ? Colors.white38 : Colors.grey),
            selectedIcon: Icon(Icons.home, color: isDark ? Colors.white : AppColors.tealDark),
            label: 'Home'),
        NavigationDestination(
            icon: Icon(Icons.search, color: isDark ? Colors.white38 : Colors.grey),
            label: 'Search'),
        NavigationDestination(
            icon: Icon(Icons.favorite_border, color: isDark ? Colors.white38 : Colors.grey),
            selectedIcon: Icon(Icons.favorite, color: isDark ? Colors.white : AppColors.tealDark),
            label: 'Saved'),
        NavigationDestination(
            icon: Icon(Icons.person_outline, color: isDark ? Colors.white38 : Colors.grey),
            label: 'Me'),
      ],
    );
  }
}

class _Header extends StatefulWidget {
  final bool isDark;
  final ThemeMode themeMode;
  final String activeTab;
  final int tokenBalance;
  final ValueChanged<String> onTabChange;
  final ValueChanged<String> onSearch;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;
  final VoidCallback onBuyTokens;
  final VoidCallback onAdminPanel;

  const _Header({required this.isDark, required this.themeMode,
      required this.activeTab, required this.tokenBalance,
      required this.onTabChange, required this.onSearch,
      required this.onToggleTheme, required this.onLogout,
      required this.onBuyTokens, required this.onAdminPanel});

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    return Container(
      decoration: BoxDecoration(
        gradient: isDark ? null : const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF3B8FE8), Color(0xFF68B5FC)],
        ),
        color: isDark ? const Color(0xFF111111) : null,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(children: [
                const AppLogo(onDark: true, height: 36),
                const Spacer(),
                // Token balance chip
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: widget.onBuyTokens,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(isDark ? 20 : 40),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withAlpha(80)),
                      ),
                      child: Row(children: [
                        const Icon(Icons.toll, size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                        Text('${widget.tokenBalance}',
                            style: const TextStyle(color: Colors.white, fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                  onTap: widget.onToggleTheme,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E1E) : Colors.white.withAlpha(51),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: isDark ? const Color(0xFF333333) : Colors.white.withAlpha(115)),
                    ),
                    child: Row(children: [
                      Icon(isDark ? Icons.light_mode : Icons.dark_mode,
                          size: 13, color: isDark ? Colors.white54 : Colors.white),
                      const SizedBox(width: 4),
                      Text(isDark ? 'Light' : 'Dark',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white54 : Colors.white)),
                    ]),
                  ),
                ),
                ),
                if (isAdminUser)
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: IconButton(
                      tooltip: 'Admin Panel',
                      icon: Icon(Icons.admin_panel_settings, size: 20,
                          color: isDark ? Colors.amber : Colors.amber[300]),
                      onPressed: widget.onAdminPanel,
                    ),
                  ),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: IconButton(
                  icon: Icon(Icons.logout, size: 18,
                      color: isDark ? Colors.white38 : Colors.white70),
                  onPressed: widget.onLogout,
                ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1A1A1A) : Colors.white.withAlpha(235),
                  borderRadius: BorderRadius.circular(24),
                  border: isDark ? Border.all(color: const Color(0xFF2E2E2E)) : null,
                ),
                child: Row(children: [
                  Icon(Icons.search, size: 16,
                      color: isDark ? Colors.white24 : Colors.grey[500]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      style: TextStyle(color: isDark ? Colors.white : Colors.black, fontSize: 13),
                      decoration: InputDecoration(
                        border: InputBorder.none, isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        hintText: 'Search rooms, mates, areas...',
                        hintStyle: TextStyle(fontSize: 13,
                            color: isDark ? Colors.white24 : Colors.grey[500]),
                      ),
                      onChanged: (v) { widget.onSearch(v); setState(() {}); },
                    ),
                  ),
                  if (_searchCtrl.text.isNotEmpty)
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () { _searchCtrl.clear(); widget.onSearch(''); setState(() {}); },
                        child: Icon(Icons.close, size: 16,
                            color: isDark ? Colors.white38 : Colors.grey[500]),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                _TabChip(label: 'All', active: widget.activeTab == 'all',
                    isDark: isDark, onTap: () => widget.onTabChange('all')),
                _TabChip(label: 'Looking for Room', active: widget.activeTab == 'room',
                    isDark: isDark, onTap: () => widget.onTabChange('room')),
                _TabChip(label: 'Looking for Mate', active: widget.activeTab == 'mate',
                    isDark: isDark, onTap: () => widget.onTabChange('mate')),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool active, isDark;
  final VoidCallback onTap;
  const _TabChip({required this.label, required this.active,
      required this.isDark, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        decoration: BoxDecoration(
          color: active ? (isDark ? const Color(0xFF0A0A0A) : const Color(0xFFF0F5FF))
              : Colors.transparent,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        ),
        child: Text(label, style: TextStyle(
          fontSize: 13,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? (isDark ? Colors.white : AppColors.tealDark)
              : Colors.white.withAlpha(140),
        )),
      ),
    ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final bool isDark, hasSearch;
  const _EmptyView({required this.isDark, required this.hasSearch});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(hasSearch ? Icons.search_off : Icons.home_outlined,
            size: 56, color: isDark ? Colors.white24 : Colors.grey[400]),
        const SizedBox(height: 12),
        Text(hasSearch ? 'No results found' : 'No listings yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600,
                color: isDark ? Colors.white38 : Colors.grey[500])),
        if (!hasSearch) ...[
          const SizedBox(height: 6),
          Text('Tap + to post the first listing',
              style: TextStyle(fontSize: 13,
                  color: isDark ? Colors.white24 : Colors.grey[400])),
        ],
      ]),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  final bool isDark;
  final String errorMessage;
  const _ErrorView({required this.onRetry, required this.isDark, this.errorMessage = 'Could not load listings'});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.error_outline, size: 48, color: Colors.orange[700]),
        const SizedBox(height: 12),
        Text(errorMessage,
            textAlign: TextAlign.center,
            style: TextStyle(color: isDark ? Colors.white70 : Colors.grey[700], fontSize: 14),
            maxLines: 3,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
          style: ElevatedButton.styleFrom(
              backgroundColor: isDark ? Colors.white : AppColors.tealDark,
              foregroundColor: isDark ? Colors.black : Colors.white),
        ),
      ]),
    );
  }
}