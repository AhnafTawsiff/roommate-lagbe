import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme.dart';

/// Human-readable label for the listing type value stored in DB.
String typeLabel(String? type) =>
    type == 'mate' ? 'Looking for Mate' : 'Looking for Room';

class ListingCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final VoidCallback? onTap;

  const ListingCard({super.key, required this.listing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final isRoom   = listing['type'] == 'room';
    final ownerName = listing['profiles']?['full_name'] ?? 'Anonymous';
    final images   = List<String>.from(listing['images'] ?? []);
    final price    = listing['price'];
    final priceStr = price is num ? price.toStringAsFixed(0) : price?.toString() ?? '0';
    final district = listing['district'] as String?;
    final suburb   = listing['suburb'] as String?;
    final location = district ?? suburb ?? '';
    final extras   = (listing['extras'] as Map<String, dynamic>?) ?? {};

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Card(
          margin: EdgeInsets.symmetric(
              horizontal: MediaQuery.of(context).size.width > 600 ? 0 : 14,
              vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: Stack(children: [
                  images.isNotEmpty
                      ? _ImageCarousel(images: images, isDark: isDark)
                      : _PlaceholderImage(isRoom: isRoom, isDark: isDark),
                  // Type badge
                  Positioned(
                    top: 10, left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white
                            : (isRoom ? AppColors.tealDark : const Color(0xFFC8880A)),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isRoom ? 'FOR ROOM' : 'FOR MATE',
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: isDark ? Colors.black : Colors.white),
                      ),
                    ),
                  ),
                  if (images.length > 1)
                    Positioned(
                      top: 10, right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Colors.black54,
                            borderRadius: BorderRadius.circular(12)),
                        child: Row(children: [
                          const Icon(Icons.photo_library, size: 11, color: Colors.white),
                          const SizedBox(width: 3),
                          Text('${images.length}',
                              style: const TextStyle(fontSize: 10,
                                  color: Colors.white, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                ]),
              ),

              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(listing['title'] ?? '',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : Colors.black),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.location_on, size: 12,
                          color: isDark ? Colors.white30 : Colors.red[400]),
                      const SizedBox(width: 3),
                      Expanded(child: Text(location,
                          style: TextStyle(fontSize: 12,
                              color: isDark ? Colors.white38 : Colors.grey[600]),
                          overflow: TextOverflow.ellipsis)),
                    ]),
                    const SizedBox(height: 8),
                    // Structured tags
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (extras['furnished'] != null)
                        _Tag(furnishedLabel(extras['furnished']), isDark),
                      if (extras['gender_pref'] != null && extras['gender_pref'] != 'any')
                        _Tag(genderLabel(extras['gender_pref']), isDark),
                      if (extras['utilities'] != null)
                        _Tag(utilitiesLabel(extras['utilities']), isDark),
                      if (extras['occupation'] != null && extras['occupation'] != 'any')
                        _Tag(occupationLabel(extras['occupation']), isDark),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Text('৳$priceStr',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : AppColors.tealDark)),
                      Text('/mo',
                          style: TextStyle(fontSize: 12,
                              color: isDark ? Colors.white38 : Colors.grey[500])),
                    ]),
                    Divider(height: 20,
                        color: isDark ? AppColors.divider : Colors.grey[200]),
                    Row(children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: isDark ? AppColors.surface : AppColors.mintBg,
                        child: Text(
                          ownerName.isNotEmpty ? ownerName[0].toUpperCase() : '?',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white54 : AppColors.tealDark),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(child: Text(ownerName,
                          style: TextStyle(fontSize: 12,
                              color: isDark ? Colors.white54 : Colors.grey[700]),
                          overflow: TextOverflow.ellipsis)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.surface
                              : AppColors.tealDark.withAlpha(20),
                          borderRadius: BorderRadius.circular(8),
                          border: isDark ? Border.all(color: AppColors.cardBorder) : null,
                        ),
                        child: Text('✓ Verified',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white38 : AppColors.tealDark)),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Tag helpers ───────────────────────────────────────────────────────────────
class _Tag extends StatelessWidget {
  final String label;
  final bool isDark;
  const _Tag(this.label, this.isDark);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
              color: isDark ? Colors.white38 : Colors.grey[600])),
    );
  }
}

String furnishedLabel(dynamic v) {
  switch (v) {
    case 'furnished':   return 'Furnished';
    case 'unfurnished': return 'Unfurnished';
    case 'partially':   return 'Partly furnished';
    default:            return v?.toString() ?? '';
  }
}

String genderLabel(dynamic v) {
  switch (v) {
    case 'male':   return 'Male only';
    case 'female': return 'Female only';
    case 'any':    return 'Any gender';
    default:       return v?.toString() ?? '';
  }
}

String utilitiesLabel(dynamic v) {
  switch (v) {
    case 'included':     return 'Utils included';
    case 'not_included': return 'Utils not incl.';
    default:             return v?.toString() ?? '';
  }
}

String occupationLabel(dynamic v) {
  switch (v) {
    case 'student':      return 'Student';
    case 'professional': return 'Professional';
    case 'any':          return 'Any';
    default:             return v?.toString() ?? '';
  }
}

// ── Image carousel ────────────────────────────────────────────────────────────
class _ImageCarousel extends StatefulWidget {
  final List<String> images;
  final bool isDark;
  const _ImageCarousel({required this.images, required this.isDark});
  @override
  State<_ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<_ImageCarousel> {
  int _current = 0;
  final _ctrl = PageController();
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: Stack(children: [
        PageView.builder(
          controller: _ctrl,
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _current = i),
          itemBuilder: (_, i) => CachedNetworkImage(
            imageUrl: widget.images[i],
            width: double.infinity, height: 180, fit: BoxFit.cover,
            placeholder: (_, __) => Container(
                color: widget.isDark ? AppColors.surface : AppColors.mintBg,
                child: const Center(child: CircularProgressIndicator(strokeWidth: 2))),
            errorWidget: (_, __, ___) => Container(
                color: widget.isDark ? AppColors.surface : AppColors.mintBg,
                child: Icon(Icons.broken_image_outlined,
                    color: widget.isDark ? Colors.white24 : Colors.grey[400], size: 36)),
          ),
        ),
        if (widget.images.length > 1)
          Positioned(
            bottom: 8, left: 0, right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.images.length, (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _current == i ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _current == i ? Colors.white : Colors.white.withAlpha(128),
                  borderRadius: BorderRadius.circular(3),
                ),
              )),
            ),
          ),
      ]),
    );
  }
}

class _PlaceholderImage extends StatelessWidget {
  final bool isRoom, isDark;
  const _PlaceholderImage({required this.isRoom, required this.isDark});
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      color: isDark
          ? AppColors.surface
          : (isRoom ? AppColors.mintBg : AppColors.yellowBg),
      child: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(isRoom ? Icons.home_outlined : Icons.people_outline,
              size: 52,
              color: isDark
                  ? Colors.white24
                  : (isRoom
                      ? AppColors.tealDark.withAlpha(89)
                      : const Color(0xFFC8880A).withAlpha(89))),
          const SizedBox(height: 6),
          Text(isRoom ? 'Looking for Room' : 'Looking for Mate',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500,
                  color: isDark
                      ? Colors.white24
                      : (isRoom
                          ? AppColors.tealDark.withAlpha(128)
                          : const Color(0xFFC8880A).withAlpha(128)))),
        ]),
      ),
    );
  }
}
