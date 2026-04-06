import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_logo.dart';
import '../../core/bd_locations.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/token_service.dart';
import '../tokens/buy_tokens_screen.dart';

// ── Top-level function for compute() ─────────────────────────────────────────
Uint8List _compressIsolate(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) return raw;
  final resized =
      decoded.width > 1200 ? img.copyResize(decoded, width: 1200) : decoded;
  return Uint8List.fromList(img.encodeJpg(resized, quality: 75));
}

class _TimeoutException implements Exception {
  final String message;
  _TimeoutException(this.message);
  @override
  String toString() => message;
}

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key});

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _formKey    = GlobalKey<FormState>();
  final _titleCtrl  = TextEditingController();
  final _priceCtrl  = TextEditingController();
  final _phoneCtrl  = TextEditingController();

  String  _type         = 'room';         // 'room' | 'mate'
  String? _district;
  String? _subArea;
  String  _furnished    = 'furnished';    // room extra
  String  _genderPref   = 'any';          // both types
  String  _utilities    = 'included';     // room extra
  String  _occupation   = 'any';          // mate extra

  bool _isLoading    = false;
  bool _isSubmitting = false;
  String _loadingStep = '';
  final List<Uint8List> _previews = [];
  final _picker = ImagePicker();

  // Token state
  int  _tokenBalance = 0;
  bool _isFree       = false;
  bool _tokenChecked = false;

  @override
  void initState() {
    super.initState();
    _loadTokenState();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTokenState() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final svc     = TokenService();
      final results = await Future.wait([
        svc.getBalance(userId),
        svc.hasFreeListingLeft(userId),
      ]);
      if (mounted) {
        setState(() {
          _tokenBalance = results[0] as int;
          _isFree       = results[1] as bool;
          _tokenChecked = true;
        });
      }
    } catch (_) {
      // Retry once on transient failure; show error state so user isn't silently shown wrong cost
      if (mounted) {
        setState(() {
          _tokenChecked = false;
          _isFree       = false;
          _tokenBalance = 0;
        });
        await Future.delayed(const Duration(seconds: 2));
        await _loadTokenState();
      }
    }
  }

  Future<Uint8List> _compress(Uint8List raw) async =>
      compute(_compressIsolate, raw);

  Future<void> _pickImage() async {
    if (_previews.length >= 4) { _snack('Max 4 images'); return; }
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final raw = await picked.readAsBytes();
      final compressed = await _compress(raw);
      setState(() => _previews.add(compressed));
    } catch (_) {
      _snack('Could not pick image');
    }
  }

  Future<String?> _uploadImage(String path, Uint8List bytes) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return null;
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      _snack('Image too large. Max 5MB per image.');
      return null;
    }
    final url = '${AppConfig.supabaseUrl}/storage/v1/object/listing-images/$path';
    try {
      final res = await http.put(Uri.parse(url), headers: {
        'Authorization': 'Bearer ${session.accessToken}',
        'Content-Type': 'image/jpeg',
        'x-upsert': 'true',
      }, body: bytes).timeout(const Duration(seconds: 30), onTimeout: () {
        throw _TimeoutException('Image upload timed out');
      });
      if (res.statusCode == 200 || res.statusCode == 201) {
        return '${AppConfig.supabaseUrl}/storage/v1/object/public/listing-images/$path';
      }
      _snack('Image upload failed (${res.statusCode})');
      return null;
    } on _TimeoutException {
      _snack('Image upload timed out.');
      return null;
    } catch (e) {
      _snack('Upload error: $e');
      return null;
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    if (_district == null) { _snack('Please select a district'); return; }
    if (_subArea == null)  { _snack('Please select a sub-area'); return; }

    // Token gate: check cost BEFORE inserting
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) { _snack('Not logged in'); return; }

    if (!_isFree && _tokenBalance < TokenCost.postListing) {
      _showInsufficientTokensSheet();
      return;
    }

    setState(() {
      _isSubmitting = true;
      _isLoading    = true;
      _loadingStep  = 'Saving listing...';
    });

    try {
      final client = Supabase.instance.client;

      // Ensure profile exists
      final existing = await client
          .from('profiles').select('id').eq('id', userId).maybeSingle()
          .timeout(const Duration(seconds: 10));
      if (existing == null) {
        await client.from('profiles').insert({
          'id': userId,
          'full_name': client.auth.currentUser?.userMetadata?['full_name'] ?? 'User',
        }).timeout(const Duration(seconds: 10));
      }

      double price;
      try {
        price = double.parse(_priceCtrl.text.trim());
        if (price <= 0) { _snack('Price must be greater than 0'); return; }
      } catch (_) {
        _snack('Invalid price'); return;
      }

      final extras = <String, dynamic>{
        'gender_pref': _genderPref,
        if (_type == 'room') 'furnished': _furnished,
        if (_type == 'room') 'utilities': _utilities,
        if (_type == 'mate') 'occupation': _occupation,
      };

      // Upload images first (before any DB writes) so we have the URLs ready.
      // Images are stored under a temp path keyed by userId+timestamp.
      List<String> imageUrls = [];
      if (_previews.isNotEmpty) {
        if (mounted) setState(() => _loadingStep = 'Uploading images...');
        final tempId = '${userId}_${DateTime.now().millisecondsSinceEpoch}';
        final futures = List.generate(_previews.length,
            (i) => _uploadImage('$tempId/img_$i.jpg', _previews[i]));
        final results = await Future.wait(futures);
        imageUrls = results.whereType<String>().toList();
      }

      if (mounted) setState(() => _loadingStep = 'Saving listing...');

      // Insert listing with images already attached
      final response = await client.from('listings').insert({
        'user_id':      userId,
        'title':        _titleCtrl.text.trim(),
        'type':         _type,
        'description':  '',
        'price':        price,
        'suburb':       '$_subArea, $_district',
        'district':     _district,
        'phone_number': _phoneCtrl.text.trim(),
        'is_active':    true,
        'images':       imageUrls,
        'extras':       extras,
      }).select().single().timeout(const Duration(seconds: 15));

      final listingId = response['id'] as String;

      // Charge tokens after we have the listing_id for the audit log
      final svc = TokenService();
      final newBalance = await svc.chargeForListing(userId, listingId);
      if (mounted) setState(() { _tokenBalance = newBalance; _isFree = false; });

      if (!mounted) return;
      _snack('Listing posted!', success: true);
      Navigator.of(context).pop(true);
    } on _TimeoutException {
      if (!mounted) return;
      _snack('Request timed out. Check your connection.');
    } catch (e) {
      if (!mounted) return;
      _snack('Error: ${e.toString().replaceAll('Exception: ', '')}');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isLoading    = false;
          _loadingStep  = '';
        });
      }
    }
  }

  void _showInsufficientTokensSheet() {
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
          const Icon(Icons.toll, size: 40, color: AppColors.tealDark),
          const SizedBox(height: 12),
          Text('Not enough tokens',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black)),
          const SizedBox(height: 8),
          Text('You need ${TokenCost.postListing} tokens to post a listing.\n'
              'You currently have $_tokenBalance tokens.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14,
                  color: isDark ? Colors.white54 : Colors.grey[600])),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                final newBalance = await Navigator.of(context).push<int>(
                  MaterialPageRoute(builder: (_) =>
                      BuyTokensScreen(currentBalance: _tokenBalance)));
                if (newBalance != null && mounted) {
                  setState(() => _tokenBalance = newBalance);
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

  void _snack(String msg, {bool success = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? Colors.green[700] : Colors.red[700],
      duration: Duration(seconds: success ? 2 : 4),
    ));
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subAreas = _district != null
        ? BdLocations.getSubAreas(_district!)
        : <String>[];

    return Scaffold(
      backgroundColor: isDark ? AppColors.black : const Color(0xFFF0F5F3),
      body: Column(children: [
        // Header
        Container(
          decoration: BoxDecoration(
            gradient: isDark ? null : const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF0B7B5E), Color(0xFF1FBF93)],
            ),
            color: isDark ? const Color(0xFF111111) : null,
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 12),
              child: Row(children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                  ),
                ),
                const AppLogo(onDark: true, height: 26),
                const Spacer(),
                // Token balance chip
                if (_tokenChecked)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(40),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withAlpha(80)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.toll, size: 13, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(_isFree ? 'Free!' : '$_tokenBalance',
                          style: const TextStyle(color: Colors.white, fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ]),
            ),
          ),
        ),

        if (_isLoading)
          LinearProgressIndicator(
            backgroundColor: isDark ? AppColors.surface : AppColors.mintBg,
            valueColor: AlwaysStoppedAnimation<Color>(
                isDark ? Colors.white : AppColors.tealDark),
          ),

        // Token cost banner
        if (_tokenChecked && !_isFree)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: isDark ? AppColors.surface : AppColors.tealDark.withAlpha(15),
            child: Row(children: [
              const Icon(Icons.toll, size: 14, color: AppColors.tealDark),
              const SizedBox(width: 6),
              Text('Posting costs ${TokenCost.postListing} tokens  •  Balance: $_tokenBalance',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: AppColors.tealDark)),
              const Spacer(),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () async {
                    final newBalance = await Navigator.of(context).push<int>(
                      MaterialPageRoute(builder: (_) =>
                          BuyTokensScreen(currentBalance: _tokenBalance)));
                    if (newBalance != null && mounted) {
                      setState(() => _tokenBalance = newBalance);
                    }
                  },
                  child: const Text('Buy tokens',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                          color: AppColors.tealDark,
                          decoration: TextDecoration.underline)),
                ),
              ),
            ]),
          ),
        if (_tokenChecked && _isFree)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.green.withAlpha(isDark ? 30 : 20),
            child: const Row(children: [
              Icon(Icons.star, size: 14, color: Colors.green),
              SizedBox(width: 6),
              Text('Your first listing is FREE!',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: Colors.green)),
            ]),
          ),

        Expanded(
          child: AbsorbPointer(
            absorbing: _isLoading,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Type ────────────────────────────────────────────────
                    _SectionLabel('Listing type', isDark),
                    const SizedBox(height: 8),
                    Row(children: [
                      _TypeChip(
                          label: 'Looking for Room',
                          value: 'room',
                          selected: _type == 'room',
                          isDark: isDark,
                          onTap: () => setState(() { _type = 'room'; })),
                      const SizedBox(width: 10),
                      _TypeChip(
                          label: 'Looking for Mate',
                          value: 'mate',
                          selected: _type == 'mate',
                          isDark: isDark,
                          onTap: () => setState(() { _type = 'mate'; })),
                    ]),
                    const SizedBox(height: 20),

                    // ── Photos ───────────────────────────────────────────────
                    _SectionLabel('Photos (max 4, auto-compressed)', isDark),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 90,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ...List.generate(_previews.length, (i) => _Thumb(
                              bytes: _previews[i],
                              isDark: isDark,
                              onRemove: () => setState(() => _previews.removeAt(i)))),
                          if (_previews.length < 4)
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: _isLoading ? null : _pickImage,
                                child: Container(
                                  width: 80, height: 80,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.surface : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: isDark
                                        ? AppColors.cardBorder : Colors.grey.shade300),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add_photo_alternate_outlined,
                                          size: 26,
                                          color: isDark ? Colors.white24 : Colors.grey[400]),
                                      const SizedBox(height: 4),
                                      Text('Add', style: TextStyle(fontSize: 11,
                                          color: isDark ? Colors.white24 : Colors.grey[400])),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── Title ───────────────────────────────────────────────
                    _SectionLabel('Title', isDark),
                    const SizedBox(height: 8),
                    _TextField(
                        controller: _titleCtrl,
                        isDark: isDark,
                        hint: _type == 'room'
                            ? 'e.g. Furnished room in Dhanmondi'
                            : 'e.g. Looking for a room in Gulshan',
                        validator: (v) => v!.trim().isEmpty ? 'Required' : null),
                    const SizedBox(height: 20),

                    // ── Location ─────────────────────────────────────────────
                    _SectionLabel('Location', isDark),
                    const SizedBox(height: 8),
                    _DropdownField<String>(
                      isDark: isDark,
                      hint: 'Select district',
                      value: _district,
                      items: BdLocations.districts,
                      labelBuilder: (v) => v,
                      onChanged: (v) => setState(() {
                        _district = v;
                        _subArea  = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    _DropdownField<String>(
                      isDark: isDark,
                      hint: 'Select area / thana',
                      value: _subArea,
                      items: subAreas,
                      labelBuilder: (v) => v,
                      enabled: _district != null,
                      onChanged: (v) => setState(() => _subArea = v),
                    ),
                    const SizedBox(height: 20),

                    // ── Rent ────────────────────────────────────────────────
                    _SectionLabel('Monthly rent (৳)', isDark),
                    const SizedBox(height: 8),
                    _TextField(
                        controller: _priceCtrl,
                        isDark: isDark,
                        hint: '8000',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v!.trim().isEmpty) return 'Required';
                          if (double.tryParse(v.trim()) == null) return 'Numbers only';
                          return null;
                        }),
                    const SizedBox(height: 20),

                    // ── Details ──────────────────────────────────────────────
                    _SectionLabel('Details', isDark),
                    const SizedBox(height: 10),
                    _OptionRow(
                      isDark: isDark,
                      label: 'Gender preference',
                      options: const ['any', 'male', 'female'],
                      labels: const ['Any', 'Male only', 'Female only'],
                      selected: _genderPref,
                      onChanged: (v) => setState(() => _genderPref = v),
                    ),
                    if (_type == 'room') ...[
                      const SizedBox(height: 10),
                      _OptionRow(
                        isDark: isDark,
                        label: 'Furnished',
                        options: const ['furnished', 'unfurnished', 'partially'],
                        labels: const ['Furnished', 'Unfurnished', 'Partially'],
                        selected: _furnished,
                        onChanged: (v) => setState(() => _furnished = v),
                      ),
                      const SizedBox(height: 10),
                      _OptionRow(
                        isDark: isDark,
                        label: 'Utilities',
                        options: const ['included', 'not_included'],
                        labels: const ['Included', 'Not included'],
                        selected: _utilities,
                        onChanged: (v) => setState(() => _utilities = v),
                      ),
                    ],
                    if (_type == 'mate') ...[
                      const SizedBox(height: 10),
                      _OptionRow(
                        isDark: isDark,
                        label: 'Occupation',
                        options: const ['any', 'student', 'professional'],
                        labels: const ['Any', 'Student', 'Professional'],
                        selected: _occupation,
                        onChanged: (v) => setState(() => _occupation = v),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // ── Phone number ─────────────────────────────────────────
                    _SectionLabel('Contact number', isDark),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.phone_locked, size: 14, color: AppColors.tealDark),
                      const SizedBox(width: 5),
                      Text('Hidden from public – viewers spend ${TokenCost.revealPhone} tokens to see it',
                          style: TextStyle(fontSize: 12,
                              color: isDark ? Colors.white38 : Colors.grey[500])),
                    ]),
                    const SizedBox(height: 8),
                    _TextField(
                        controller: _phoneCtrl,
                        isDark: isDark,
                        hint: '01XXXXXXXXX',
                        keyboardType: TextInputType.phone,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Required';
                          final n = v.trim().replaceAll(RegExp(r'\s|-'), '');
                          if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(n)) {
                            return 'Enter a valid BD number (01XXXXXXXXX)';
                          }
                          return null;
                        }),
                    const SizedBox(height: 32),

                    // ── Submit ───────────────────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark ? Colors.white : AppColors.tealDark,
                          foregroundColor: isDark ? Colors.black : Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        child: _isLoading
                            ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                SizedBox(width: 18, height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2,
                                        color: isDark ? Colors.black : Colors.white)),
                                const SizedBox(width: 12),
                                Flexible(child: Text(
                                    _loadingStep.isNotEmpty ? _loadingStep : 'Posting...',
                                    style: TextStyle(fontSize: 13,
                                        color: isDark ? Colors.black : Colors.white),
                                    overflow: TextOverflow.ellipsis)),
                              ])
                            : Text(
                                _isFree
                                    ? 'Post Listing (Free)'
                                    : 'Post Listing (${TokenCost.postListing} tokens)',
                                style: const TextStyle(fontSize: 16,
                                    fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ── Reusable form widgets ─────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  final bool isDark;
  const _SectionLabel(this.text, this.isDark);
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
          color: isDark ? Colors.white60 : Colors.grey[700]));
}

class _TextField extends StatelessWidget {
  final TextEditingController controller;
  final bool isDark;
  final String hint;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  const _TextField({required this.controller, required this.isDark,
      required this.hint, this.keyboardType, this.validator});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(color: isDark ? Colors.white : Colors.black, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.grey[400], fontSize: 14),
        filled: true,
        fillColor: isDark ? AppColors.surface : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isDark ? AppColors.cardBorder : Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isDark ? AppColors.cardBorder : Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isDark ? Colors.white30 : AppColors.tealDark, width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

class _DropdownField<T> extends StatelessWidget {
  final bool isDark;
  final String hint;
  final T? value;
  final List<T> items;
  final String Function(T) labelBuilder;
  final ValueChanged<T?> onChanged;
  final bool enabled;
  const _DropdownField({required this.isDark, required this.hint,
      required this.value, required this.items, required this.labelBuilder,
      required this.onChanged, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: (enabled ? (isDark ? AppColors.surface : Colors.white)
            : (isDark ? AppColors.black : Colors.grey.shade100)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(hint,
                style: TextStyle(color: isDark ? Colors.white24 : Colors.grey[400], fontSize: 14)),
          ),
          isExpanded: true,
          icon: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Icon(Icons.keyboard_arrow_down,
                color: isDark ? Colors.white38 : Colors.grey[500]),
          ),
          dropdownColor: isDark ? AppColors.card : Colors.white,
          borderRadius: BorderRadius.circular(12),
          items: items.map((item) => DropdownMenuItem<T>(
            value: item,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(labelBuilder(item),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black, fontSize: 14)),
            ),
          )).toList(),
          onChanged: enabled ? onChanged : null,
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  final bool isDark;
  final String label;
  final List<String> options;
  final List<String> labels;
  final String selected;
  final ValueChanged<String> onChanged;
  const _OptionRow({required this.isDark, required this.label,
      required this.options, required this.labels,
      required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.card : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
            color: isDark ? Colors.white54 : Colors.grey[600])),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (int i = 0; i < options.length; i++)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onChanged(options[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected == options[i]
                        ? (isDark ? Colors.white : AppColors.tealDark)
                        : (isDark ? AppColors.surface : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(8),
                    border: selected == options[i]
                        ? null
                        : Border.all(color: isDark
                            ? AppColors.cardBorder : Colors.grey.shade300),
                  ),
                  child: Text(labels[i],
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                          color: selected == options[i]
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white54 : Colors.grey[600]))),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label, value;
  final bool selected, isDark;
  final VoidCallback onTap;
  const _TypeChip({required this.label, required this.value,
      required this.selected, required this.isDark, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? Colors.white : AppColors.tealDark)
                : (isDark ? AppColors.surface : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected
                ? (isDark ? Colors.white : AppColors.tealDark)
                : (isDark ? AppColors.cardBorder : Colors.grey.shade300)),
          ),
          child: Text(label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                  color: selected
                      ? (isDark ? Colors.black : Colors.white)
                      : (isDark ? Colors.white54 : Colors.grey[600]))),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final Uint8List bytes;
  final bool isDark;
  final VoidCallback onRemove;
  const _Thumb({required this.bytes, required this.isDark, required this.onRemove});
  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Container(
        width: 80, height: 80,
        margin: const EdgeInsets.only(right: 8),
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
            color: isDark ? AppColors.surface : Colors.grey[200]),
        child: Image.memory(bytes, fit: BoxFit.cover, width: 80, height: 80),
      ),
      Positioned(
        top: 2, right: 10,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 20, height: 20,
              decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 12, color: Colors.white),
            ),
          ),
        ),
      ),
    ]);
  }
}
