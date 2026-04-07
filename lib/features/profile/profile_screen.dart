import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import '../../core/app_logo.dart';
import '../../core/theme.dart';
import '../../core/token_service.dart';
import '../listings/listing_card.dart';
import '../listings/listing_detail_screen.dart';
import '../auth/auth_screen.dart';
import '../tokens/buy_tokens_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _client = Supabase.instance.client;
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _myListings = [];
  bool _isLoading = true;
  String? _error;
  int _tokenBalance = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() { _isLoading = true; _error = null; });

    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() { _isLoading = false; _error = 'Not logged in.'; });
      return;
    }

    try {
      // maybeSingle() returns null instead of hanging when row doesn't exist
      var profile = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 10));

      // Auto-create profile if missing
      if (profile == null) {
        final fullName = _client.auth.currentUser?.userMetadata?['full_name']
            ?? _client.auth.currentUser?.email?.split('@').first
            ?? 'User';
        await _client.from('profiles').insert({
          'id': userId,
          'full_name': fullName,
        }).timeout(const Duration(seconds: 10));
        profile = await _client
            .from('profiles')
            .select()
            .eq('id', userId)
            .maybeSingle()
            .timeout(const Duration(seconds: 10));
      }

      final listings = await _client
          .from('listings')
          .select('*, profiles(full_name)')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .timeout(const Duration(seconds: 15));

      int balance = 0;
      try {
        balance = await TokenService().getBalance(userId);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _profile = profile;
          _myListings = List<Map<String, dynamic>>.from(listings);
          _tokenBalance = balance;
          _isLoading = false;
        });
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Request timed out. Check your connection and try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Error loading profile. Pull down to retry.';
        });
      }
    }
  }

  Future<void> _toggleListing(String id, bool currentlyActive) async {
    try {
      await _client.from('listings')
          .update({'is_active': !currentlyActive})
          .eq('id', id)
          .timeout(const Duration(seconds: 10));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Listing ${!currentlyActive ? 'shown' : 'hidden'}'),
            backgroundColor: Colors.green[700],
            duration: const Duration(seconds: 2)),
        );
      }
      if (mounted) _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Failed to update listing'),
            backgroundColor: Colors.red[700]),
        );
      }
    }
  }

  Future<void> _deleteListing(String id) async {
    try {
      await _client.from('listings')
          .delete()
          .eq('id', id)
          .timeout(const Duration(seconds: 10));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Listing deleted'),
            backgroundColor: Colors.green[700],
            duration: const Duration(seconds: 2)),
        );
      }
      if (mounted) _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Failed to delete listing'),
            backgroundColor: Colors.red[700]),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final name = _profile?['full_name'] ?? _client.auth.currentUser?.email ?? 'User';
    final email = _client.auth.currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: isDark ? AppColors.black : const Color(0xFFF0F5FF),
      body: Column(
        children: [
          // Header
          Container(
            decoration: BoxDecoration(
              gradient: isDark ? null : const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF3B8FE8), Color(0xFF68B5FC)],
              ),
              color: isDark ? const Color(0xFF111111) : null,
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 16, 20),
                child: Row(children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const AppLogo(onDark: true, height: 36),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.logout, color: Colors.white70, size: 20),
                    onPressed: () async {
                      await _client.auth.signOut();
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                        (route) => false,
                      );
                    },
                  ),
                ]),
              ),
            ),
          ),

          // Body
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(
                    color: isDark ? Colors.white : AppColors.tealDark))
                : _error != null
                    ? _ErrorView(message: _error!, onRetry: _loadData, isDark: isDark)
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        color: isDark ? Colors.white : AppColors.tealDark,
                        child: ListView(
                          children: [
                            // Profile card
                            Container(
                              margin: const EdgeInsets.all(16),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.card : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: isDark
                                    ? Border.all(color: AppColors.cardBorder)
                                    : null,
                              ),
                              child: Row(children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor:
                                      isDark ? AppColors.surface : AppColors.mintBg,
                                  child: Text(
                                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                                    style: TextStyle(fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : AppColors.tealDark),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: TextStyle(fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : Colors.black)),
                                    const SizedBox(height: 3),
                                    Text(email, style: TextStyle(fontSize: 13,
                                        color: isDark ? Colors.white38 : Colors.grey[600])),
                                  ],
                                )),
                              ]),
                            ),

                            // Stats
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Row(children: [
                                _StatBox(
                                  label: 'Total Listings',
                                  value: '${_myListings.length}',
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 12),
                                _StatBox(
                                  label: 'Active',
                                  value: '${_myListings.where((l) => l['is_active'] == true).length}',
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 12),
                                _StatBox(
                                  label: 'Tokens',
                                  value: '$_tokenBalance',
                                  isDark: isDark,
                                  accent: true,
                                ),
                              ]),
                            ),
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () async {
                                    final newBal = await Navigator.of(context).push<int>(
                                      MaterialPageRoute(builder: (_) =>
                                          BuyTokensScreen(currentBalance: _tokenBalance)));
                                    if (newBal != null && mounted) {
                                      setState(() => _tokenBalance = newBal);
                                    }
                                  },
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.tealDark.withAlpha(40)
                                          : AppColors.tealDark.withAlpha(15),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color: AppColors.tealDark.withAlpha(isDark ? 80 : 50)),
                                    ),
                                    child: const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.toll, size: 15, color: AppColors.tealDark),
                                        SizedBox(width: 7),
                                        Text('Buy Tokens',
                                            style: TextStyle(fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.tealDark)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // My listings label
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                              child: Text('My Listings (${_myListings.length})',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white : Colors.black)),
                            ),

                            if (_myListings.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(32),
                                child: Center(
                                  child: Column(children: [
                                    Icon(Icons.home_outlined, size: 48,
                                        color: isDark ? Colors.white24 : Colors.grey[400]),
                                    const SizedBox(height: 12),
                                    Text('No listings yet',
                                        style: TextStyle(
                                            color: isDark ? Colors.white38 : Colors.grey[500])),
                                  ]),
                                ),
                              )
                            else
                              ..._myListings.map((listing) => Stack(
                                children: [
                                  Opacity(
                                    opacity: listing['is_active'] == true ? 1.0 : 0.5,
                                    child: ListingCard(
                                      listing: listing,
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(builder: (_) =>
                                            ListingDetailScreen(listing: listing))),
                                    ),
                                  ),
                                  Positioned(
                                    top: 16, right: 20,
                                    child: Row(children: [
                                      _ActionBtn(
                                        label: listing['is_active'] == true ? 'Hide' : 'Show',
                                        color: listing['is_active'] == true
                                            ? Colors.orange : Colors.green,
                                        onTap: () => _toggleListing(
                                            listing['id'], listing['is_active'] == true),
                                      ),
                                      const SizedBox(width: 6),
                                      _ActionBtn(
                                        label: 'Delete',
                                        color: Colors.red,
                                        onTap: () => showDialog(
                                          context: context,
                                          builder: (_) => AlertDialog(
                                            title: const Text('Delete listing?'),
                                            content: const Text('This cannot be undone.'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(context),
                                                child: const Text('Cancel'),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  Navigator.pop(context);
                                                  _deleteListing(listing['id']);
                                                },
                                                child: const Text('Delete',
                                                    style: TextStyle(color: Colors.red)),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ]),
                                  ),
                                ],
                              )),

                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionBtn({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(8)),
          child: Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 11,
                  fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label, value;
  final bool isDark;
  final bool accent;
  const _StatBox({required this.label, required this.value,
      required this.isDark, this.accent = false});

  @override
  Widget build(BuildContext context) {
    final valueColor = accent
        ? AppColors.tealDark
        : (isDark ? Colors.white : AppColors.tealDark);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.card : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: isDark ? Border.all(color: AppColors.cardBorder) : null,
        ),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (accent) ...[
              const Icon(Icons.toll, size: 14, color: AppColors.tealDark),
              const SizedBox(width: 3),
            ],
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800,
                color: valueColor)),
          ]),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12,
              color: isDark ? Colors.white38 : Colors.grey[600])),
        ]),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final bool isDark;
  const _ErrorView({required this.message, required this.onRetry, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.error_outline, size: 48,
              color: isDark ? Colors.white24 : Colors.grey[400]),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center,
              style: TextStyle(color: isDark ? Colors.white38 : Colors.grey[600])),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? Colors.white : AppColors.tealDark,
                foregroundColor: isDark ? Colors.black : Colors.white),
            child: const Text('Retry'),
          ),
        ]),
      ),
    );
  }
}