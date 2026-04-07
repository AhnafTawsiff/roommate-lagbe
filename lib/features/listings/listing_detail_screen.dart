import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme.dart';
import '../../core/token_service.dart';
import '../tokens/buy_tokens_screen.dart';
import 'listing_card.dart' show typeLabel, furnishedLabel, genderLabel, utilitiesLabel, occupationLabel;

class ListingDetailScreen extends StatefulWidget {
  final Map<String, dynamic> listing;
  const ListingDetailScreen({super.key, required this.listing});

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  bool _phoneRevealed    = false;
  bool _revealLoading    = false;
  int  _tokenBalance     = 0;
  int  _freeRevealsLeft  = 0;

  @override
  void initState() {
    super.initState();
    _initTokenState();
  }

  Future<void> _initTokenState() async {
    final userId    = Supabase.instance.client.auth.currentUser?.id;
    final listingId = widget.listing['id'] as String?;
    if (userId == null || listingId == null) return;
    try {
      final svc     = TokenService();
      final results = await Future.wait([
        svc.getBalance(userId),
        svc.hasRevealedPhone(userId, listingId),
        svc.getFreeRevealsLeft(userId),
      ]);
      if (mounted) {
        setState(() {
          _tokenBalance    = results[0] as int;
          _phoneRevealed   = results[1] as bool;
          _freeRevealsLeft = results[2] as int;
        });
      }
    } catch (_) {}
  }

  Future<void> _revealPhone() async {
    final userId    = Supabase.instance.client.auth.currentUser?.id;
    final listingId = widget.listing['id'] as String?;
    if (userId == null || listingId == null) return;

    if (_freeRevealsLeft <= 0 && _tokenBalance < TokenCost.revealPhone) {
      _showBuySheet();
      return;
    }

    setState(() => _revealLoading = true);
    try {
      final svc        = TokenService();
      final newBalance = await svc.chargeForPhoneReveal(userId, listingId);
      final freeLeft   = await svc.getFreeRevealsLeft(userId);
      if (mounted) {
        setState(() {
          _phoneRevealed   = true;
          _tokenBalance    = newBalance;
          _freeRevealsLeft = freeLeft;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceAll('Exception: ', '')),
        backgroundColor: Colors.red[700],
      ));
    } finally {
      if (mounted) setState(() => _revealLoading = false);
    }
  }

  void _showBuySheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.card : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Icon(Icons.phone_locked, size: 36, color: AppColors.tealDark),
          const SizedBox(height: 12),
          Text('Not enough tokens',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black)),
          const SizedBox(height: 6),
          Text('You need ${TokenCost.revealPhone} tokens to reveal this number.\n'
              'Current balance: $_tokenBalance tokens.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13,
                  color: isDark ? Colors.white54 : Colors.grey[600])),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity, height: 50,
            child: ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                final newBal = await Navigator.of(context).push<int>(
                  MaterialPageRoute(builder: (_) =>
                      BuyTokensScreen(currentBalance: _tokenBalance)));
                if (newBal != null && mounted) {
                  setState(() => _tokenBalance = newBal);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? Colors.white : AppColors.tealDark,
                foregroundColor: isDark ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: const Text('Buy Tokens',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark       = Theme.of(context).brightness == Brightness.dark;
    final images       = List<String>.from(widget.listing['images'] ?? []);
    final isRoom       = widget.listing['type'] == 'room';
    final price        = widget.listing['price'];
    final priceStr     = price is num ? price.toStringAsFixed(0) : price?.toString() ?? '0';
    final ownerName    = widget.listing['profiles']?['full_name'] ?? 'Anonymous';
    final currentUser  = Supabase.instance.client.auth.currentUser;
    final isOwner      = widget.listing['user_id'] == currentUser?.id;
    final district     = widget.listing['district'] as String?;
    final suburb       = widget.listing['suburb'] as String?;
    final location     = district ?? suburb ?? '';
    final extras       = (widget.listing['extras'] as Map<String, dynamic>?) ?? {};
    final phoneNumber  = widget.listing['phone_number'] as String? ?? '';

    return Scaffold(
      backgroundColor: isDark ? AppColors.black : const Color(0xFFF0F5FF),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: images.isNotEmpty ? 300 : 200,
            pinned: true,
            backgroundColor: isDark ? const Color(0xFF111111) : AppColors.tealDark,
            leading: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                      color: Colors.black45, shape: BoxShape.circle),
                  child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: images.isNotEmpty
                  ? _FullImageCarousel(images: images, isDark: isDark)
                  : Container(
                      color: isDark
                          ? AppColors.surface
                          : (isRoom ? AppColors.mintBg : AppColors.yellowBg),
                      child: Center(
                        child: Icon(
                          isRoom ? Icons.home_outlined : Icons.people_outline,
                          size: 80,
                          color: isDark ? Colors.white24
                              : (isRoom
                                  ? AppColors.tealDark.withAlpha(89)
                                  : const Color(0xFFC8880A).withAlpha(89)),
                        ),
                      ),
                    ),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Type + owner badges ──────────────────────────────────
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isRoom ? AppColors.tealDark : const Color(0xFFC8880A),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(typeLabel(widget.listing['type']),
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
                              letterSpacing: 0.8, color: Colors.white)),
                    ),
                    if (isOwner) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue.withAlpha(30),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.blue.withAlpha(80)),
                        ),
                        child: const Text('Your listing',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                                color: Colors.blue)),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 12),

                  // ── Title ────────────────────────────────────────────────
                  Text(widget.listing['title'] ?? '',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black)),
                  const SizedBox(height: 8),

                  // ── Location ─────────────────────────────────────────────
                  Row(children: [
                    Icon(Icons.location_on, size: 14,
                        color: isDark ? Colors.white38 : Colors.red[400]),
                    const SizedBox(width: 4),
                    Text(location,
                        style: TextStyle(fontSize: 14,
                            color: isDark ? Colors.white54 : Colors.grey[600])),
                  ]),
                  const SizedBox(height: 16),

                  // ── Price ─────────────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.tealDark.withAlpha(40)
                          : AppColors.tealDark.withAlpha(15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.tealDark.withAlpha(isDark ? 60 : 40)),
                    ),
                    child: Row(children: [
                      Text('৳$priceStr',
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900,
                              color: isDark ? Colors.white : AppColors.tealDark)),
                      Text(' / month',
                          style: TextStyle(fontSize: 14,
                              color: isDark ? Colors.white38 : Colors.grey[500])),
                    ]),
                  ),
                  const SizedBox(height: 20),

                  // ── Structured details ────────────────────────────────────
                  Text('Details',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black)),
                  const SizedBox(height: 10),
                  _DetailsGrid(extras: extras, isDark: isDark),
                  const SizedBox(height: 20),

                  Divider(color: isDark ? AppColors.divider : Colors.grey[200]),
                  const SizedBox(height: 16),

                  // ── Posted by ─────────────────────────────────────────────
                  Text('Posted by',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white38 : Colors.grey[500])),
                  const SizedBox(height: 10),
                  Row(children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: isDark ? AppColors.surface : AppColors.mintBg,
                      child: Text(
                        ownerName.isNotEmpty ? ownerName[0].toUpperCase() : '?',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white54 : AppColors.tealDark),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(ownerName,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black)),
                      const SizedBox(height: 2),
                      Text('Verified member',
                          style: TextStyle(fontSize: 12,
                              color: isDark ? Colors.white38 : Colors.grey[500])),
                    ]),
                  ]),
                  const SizedBox(height: 24),

                  // ── Phone reveal section ──────────────────────────────────
                  if (!isOwner) ...[
                    _PhoneRevealSection(
                      phoneNumber:     phoneNumber,
                      revealed:        _phoneRevealed,
                      loading:         _revealLoading,
                      tokenBalance:    _tokenBalance,
                      freeRevealsLeft: _freeRevealsLeft,
                      isDark:          isDark,
                      onReveal:        _revealPhone,
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── WhatsApp button — only shown after phone is revealed ───
                  if (!isOwner && _phoneRevealed && phoneNumber.isNotEmpty)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            backgroundColor: isDark ? AppColors.card : Colors.white,
                            shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(20))),
                            builder: (_) => _ContactSheet(
                                ownerName: ownerName,
                                phoneNumber: phoneNumber,
                                isDark: isDark),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Message on WhatsApp',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Details grid ──────────────────────────────────────────────────────────────
class _DetailsGrid extends StatelessWidget {
  final Map<String, dynamic> extras;
  final bool isDark;
  const _DetailsGrid({required this.extras, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final items = <_DetailItem>[];

    if (extras['furnished'] != null) {
      items.add(_DetailItem(Icons.chair_outlined, 'Furnished',
          furnishedLabel(extras['furnished'])));
    }
    if (extras['gender_pref'] != null) {
      items.add(_DetailItem(Icons.wc, 'Gender pref.',
          genderLabel(extras['gender_pref'])));
    }
    if (extras['utilities'] != null) {
      items.add(_DetailItem(Icons.electric_bolt_outlined, 'Utilities',
          utilitiesLabel(extras['utilities'])));
    }
    if (extras['occupation'] != null) {
      items.add(_DetailItem(Icons.work_outline, 'Occupation',
          occupationLabel(extras['occupation'])));
    }

    if (items.isEmpty) {
      return Text('No additional details provided.',
          style: TextStyle(fontSize: 13,
              color: isDark ? Colors.white38 : Colors.grey[500]));
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items.map((item) => _DetailTile(item: item, isDark: isDark)).toList(),
    );
  }
}

class _DetailItem {
  final IconData icon;
  final String label, value;
  const _DetailItem(this.icon, this.label, this.value);
}

class _DetailTile extends StatelessWidget {
  final _DetailItem item;
  final bool isDark;
  const _DetailTile({required this.item, required this.isDark});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.card : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(item.icon, size: 18, color: AppColors.tealDark),
        const SizedBox(height: 6),
        Text(item.label,
            style: TextStyle(fontSize: 11,
                color: isDark ? Colors.white38 : Colors.grey[500])),
        const SizedBox(height: 2),
        Text(item.value,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black)),
      ]),
    );
  }
}


// ── Phone reveal section ──────────────────────────────────────────────────────
class _PhoneRevealSection extends StatelessWidget {
  final String phoneNumber;
  final bool revealed, loading;
  final int tokenBalance, freeRevealsLeft;
  final bool isDark;
  final VoidCallback onReveal;
  const _PhoneRevealSection({
    required this.phoneNumber, required this.revealed, required this.loading,
    required this.tokenBalance, required this.freeRevealsLeft,
    required this.isDark, required this.onReveal,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.card : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.phone, size: 16, color: AppColors.tealDark),
          const SizedBox(width: 8),
          Text('Contact Number',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black)),
          const Spacer(),
          if (!revealed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (freeRevealsLeft > 0 ? Colors.green : AppColors.tealDark)
                    .withAlpha(isDark ? 40 : 20),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                freeRevealsLeft > 0
                    ? 'Free ($freeRevealsLeft left)'
                    : '${TokenCost.revealPhone} tokens',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: freeRevealsLeft > 0 ? Colors.green[700] : AppColors.tealDark),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        if (revealed && phoneNumber.isNotEmpty) ...[
          Row(children: [
            Expanded(
              child: Text(phoneNumber,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: isDark ? Colors.white : Colors.black)),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: phoneNumber));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Number copied'),
                    duration: Duration(seconds: 1),
                  ));
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surface : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.copy, size: 16,
                      color: isDark ? Colors.white54 : Colors.grey[600]),
                ),
              ),
            ),
          ]),
        ] else if (revealed && phoneNumber.isEmpty) ...[
          Text('No phone number provided by the poster.',
              style: TextStyle(fontSize: 13,
                  color: isDark ? Colors.white38 : Colors.grey[500])),
        ] else ...[
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surface : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('•••  ••••  ••••',
                  style: TextStyle(fontSize: 18, letterSpacing: 2,
                      color: isDark ? Colors.white38 : Colors.grey[400],
                      fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: loading ? null : onReveal,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white : AppColors.tealDark,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: loading
                        ? Center(child: SizedBox(width: 16, height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2,
                                color: isDark ? Colors.black : Colors.white)))
                        : Text(
                            freeRevealsLeft > 0
                                ? 'Reveal Free ($freeRevealsLeft left)'
                                : 'Reveal (${TokenCost.revealPhone} tokens)',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                                color: isDark ? Colors.black : Colors.white)),
                  ),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text('Balance: $tokenBalance tokens',
              style: TextStyle(fontSize: 11,
                  color: isDark ? Colors.white30 : Colors.grey[400])),
        ],
      ]),
    );
  }
}

// ── Full image carousel ───────────────────────────────────────────────────────
class _FullImageCarousel extends StatefulWidget {
  final List<String> images;
  final bool isDark;
  const _FullImageCarousel({required this.images, required this.isDark});
  @override
  State<_FullImageCarousel> createState() => _FullImageCarouselState();
}

class _FullImageCarouselState extends State<_FullImageCarousel> {
  int _current = 0;
  final _ctrl = PageController();
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      PageView.builder(
        controller: _ctrl,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _current = i),
        itemBuilder: (_, i) => CachedNetworkImage(
          imageUrl: widget.images[i], fit: BoxFit.cover, width: double.infinity,
          placeholder: (_, __) => Container(
              color: widget.isDark ? AppColors.surface : AppColors.mintBg,
              child: const Center(child: CircularProgressIndicator(strokeWidth: 2))),
          errorWidget: (_, __, ___) => Container(
              color: widget.isDark ? AppColors.surface : AppColors.mintBg,
              child: Icon(Icons.broken_image_outlined,
                  color: widget.isDark ? Colors.white24 : Colors.grey[400], size: 48)),
        ),
      ),
      Positioned(top: 50, right: 14,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Colors.black54,
              borderRadius: BorderRadius.circular(12)),
          child: Text('${_current + 1} / ${widget.images.length}',
              style: const TextStyle(color: Colors.white, fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ),
      ),
      if (widget.images.length > 1)
        Positioned(bottom: 12, left: 0, right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.images.length, (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _current == i ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: _current == i ? Colors.white : Colors.white.withAlpha(128),
                borderRadius: BorderRadius.circular(4),
              ),
            )),
          ),
        ),
    ]);
  }
}

// ── Contact bottom sheet ──────────────────────────────────────────────────────
class _ContactSheet extends StatelessWidget {
  final String ownerName;
  final String phoneNumber;
  final bool isDark;
  const _ContactSheet({required this.ownerName, required this.phoneNumber,
      required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.grey[400],
                borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 20),
        Text('Contact $ownerName',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black)),
        const SizedBox(height: 8),
        Text(phoneNumber,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: isDark ? Colors.white : Colors.black)),
        const SizedBox(height: 24),
        _ContactRow(
          icon: Icons.chat,
          label: 'Message on WhatsApp',
          color: const Color(0xFF25D366),
          isDark: isDark,
          onTap: () async {
            // BD numbers: 01XXXXXXXXX → wa.me/8801XXXXXXXXX
            final cleaned = phoneNumber.replaceAll(RegExp(r'\D'), '');
            final waNumber = cleaned.startsWith('0')
                ? '880${cleaned.substring(1)}'
                : cleaned;
            final uri = Uri.parse('https://wa.me/$waNumber');
            if (await canLaunchUrl(uri)) await launchUrl(uri);
          },
        ),
        const SizedBox(height: 16),
      ]),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isDark;
  final VoidCallback? onTap;
  const _ContactRow({required this.icon, required this.label,
      required this.color, required this.isDark, this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withAlpha(25),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : Colors.black)),
            const Spacer(),
            Icon(Icons.arrow_forward_ios, size: 14,
                color: isDark ? Colors.white24 : Colors.grey[400]),
          ]),
        ),
      ),
    );
  }
}
