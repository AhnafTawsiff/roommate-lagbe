import 'package:supabase_flutter/supabase_flutter.dart';

class TokenCost {
  static const int postListing = 40;
  static const int revealPhone = 3;
}

class _TxnType {
  static const String purchase          = 'purchase';
  static const String postListingFree   = 'post_listing_free';
  static const String postListing       = 'post_listing';
  static const String phoneReveal       = 'phone_reveal';
  static const String phoneRevealFree   = 'phone_reveal_free';
}

const int freeRevealQuota = 2;

class TokenPack {
  final String label;
  final int tokens;
  final int priceTk;
  const TokenPack({required this.label, required this.tokens, required this.priceTk});
}

const List<TokenPack> tokenPacks = [
  TokenPack(label: 'Starter',  tokens: 50,  priceTk: 100),
  TokenPack(label: 'Standard', tokens: 120, priceTk: 200),
  TokenPack(label: 'Pro',      tokens: 300, priceTk: 450),
];

class TokenService {
  final _db = Supabase.instance.client;

  /// Called once right after auth.signUp succeeds.
  /// Creates the profiles row with the correct token allocation:
  ///   landlord → 0 tokens, free_listing_used = false  (1 free listing)
  ///   seeker   → 12 tokens, free_listing_used = true   (12 free tokens)
  static Future<void> initializeNewUserProfile({
    required String userId,
    required String fullName,
    required String phone,
    required String userType,
  }) async {
    final db = Supabase.instance.client;
    final isSeeker = userType == 'seeker';
    await db.from('profiles').insert({
      'id':                userId,
      'full_name':         fullName,
      'phone':             phone,
      'user_type':         userType,
      'token_balance':     isSeeker ? 6 : 0,
      'free_listing_used': isSeeker,   // seekers have no free listing; landlords do
      'free_reveals_used': 0,          // everyone gets 2 free phone reveals
    });
  }

  Future<int> getBalance(String userId) async {
    final row = await _db
        .from('profiles')
        .select('token_balance')
        .eq('id', userId)
        .single();
    return (row['token_balance'] as int?) ?? 0;
  }

  Future<bool> hasFreeListingLeft(String userId) async {
    final row = await _db
        .from('profiles')
        .select('free_listing_used')
        .eq('id', userId)
        .single();
    return (row['free_listing_used'] as bool?) != true;
  }

  /// Returns updated balance. Throws on insufficient tokens.
  Future<int> chargeForListing(String userId, String listingId) async {
    // Fetch both fields in one round-trip.
    final row = await _db
        .from('profiles')
        .select('token_balance, free_listing_used')
        .eq('id', userId)
        .single();
    final isFree  = (row['free_listing_used'] as bool?) != true;
    final balance = (row['token_balance'] as int?) ?? 0;

    if (isFree) {
      await Future.wait([
        _db.from('profiles')
            .update({'free_listing_used': true}).eq('id', userId),
        _db.from('token_transactions').insert({
          'user_id': userId, 'amount': 0,
          'type': _TxnType.postListingFree,
          'listing_id': listingId, 'status': 'completed',
        }),
      ]);
      return balance;
    }

    if (balance < TokenCost.postListing) {
      throw Exception('Not enough tokens. You need ${TokenCost.postListing} tokens to post a listing.');
    }

    final newBalance = balance - TokenCost.postListing;
    await Future.wait([
      _db.from('profiles')
          .update({'token_balance': newBalance}).eq('id', userId),
      _db.from('token_transactions').insert({
        'user_id': userId, 'amount': -TokenCost.postListing,
        'type': _TxnType.postListing,
        'listing_id': listingId, 'status': 'completed',
      }),
    ]);
    return newBalance;
  }

  Future<bool> hasRevealedPhone(String userId, String listingId) async {
    final rows = await _db
        .from('phone_reveals')
        .select('id')
        .eq('user_id', userId)
        .eq('listing_id', listingId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  Future<int> getFreeRevealsLeft(String userId) async {
    final row = await _db
        .from('profiles')
        .select('free_reveals_used')
        .eq('id', userId)
        .single();
    final used = (row['free_reveals_used'] as int?) ?? 0;
    return (freeRevealQuota - used).clamp(0, freeRevealQuota);
  }

  /// Uses free reveal quota first (2 per account), then deducts tokens.
  /// Returns updated token balance.
  Future<int> chargeForPhoneReveal(String userId, String listingId) async {
    // Fetch everything needed in one go.
    final row = await _db
        .from('profiles')
        .select('token_balance, free_reveals_used')
        .eq('id', userId)
        .single();
    final balance      = (row['token_balance'] as int?) ?? 0;
    final revealsUsed  = (row['free_reveals_used'] as int?) ?? 0;

    final alreadyRevealed = await hasRevealedPhone(userId, listingId);
    if (alreadyRevealed) return balance;

    final isFreeReveal = revealsUsed < freeRevealQuota;

    if (!isFreeReveal && balance < TokenCost.revealPhone) {
      throw Exception(
          'Not enough tokens. You need ${TokenCost.revealPhone} tokens to reveal this number.');
    }

    if (isFreeReveal) {
      await Future.wait([
        _db.from('profiles')
            .update({'free_reveals_used': revealsUsed + 1}).eq('id', userId),
        _db.from('phone_reveals').insert({
          'user_id': userId, 'listing_id': listingId,
        }),
        _db.from('token_transactions').insert({
          'user_id': userId, 'amount': 0,
          'type': _TxnType.phoneRevealFree,
          'listing_id': listingId, 'status': 'completed',
        }),
      ]);
      return balance;
    }

    final newBalance = balance - TokenCost.revealPhone;
    await Future.wait([
      _db.from('profiles')
          .update({'token_balance': newBalance}).eq('id', userId),
      _db.from('phone_reveals').insert({
        'user_id': userId, 'listing_id': listingId,
      }),
      _db.from('token_transactions').insert({
        'user_id': userId, 'amount': -TokenCost.revealPhone,
        'type': _TxnType.phoneReveal,
        'listing_id': listingId, 'status': 'completed',
      }),
    ]);
    return newBalance;
  }

  /// Submits a purchase request. Tokens are NOT credited yet —
  /// they will be credited after the admin verifies the bKash payment.
  /// Throws if the bKash Transaction ID has already been used.
  Future<void> submitPurchaseRequest({
    required String userId,
    required int tokens,
    required int priceTk,
    required String bkashTxnId,
  }) async {
    // Check for duplicate transaction ID before inserting.
    final existing = await _db
        .from('token_transactions')
        .select('id')
        .eq('reference', bkashTxnId)
        .limit(1);
    if ((existing as List).isNotEmpty) {
      throw Exception(
          'This bKash Transaction ID has already been used. '
          'Each TxnID can only be submitted once.');
    }

    try {
      await _db.from('token_transactions').insert({
        'user_id': userId, 'amount': tokens,
        'type': _TxnType.purchase,
        'reference': bkashTxnId, 'price_tk': priceTk,
        'status': 'pending_verification',
      });
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw Exception(
            'This bKash Transaction ID has already been used. '
            'Each TxnID can only be submitted once.');
      }
      rethrow;
    }
  }

  /// Admin only — fetches all pending purchase requests.
  Future<List<Map<String, dynamic>>> getPendingPurchases() async {
    final result = await _db.rpc('get_pending_purchases');
    return List<Map<String, dynamic>>.from(result as List);
  }

  /// Admin only — approves a purchase and credits tokens to the user.
  Future<void> approvePurchase(String txnId) async {
    await _db.rpc('approve_token_purchase', params: {'p_txn_id': txnId});
  }

  /// Admin only — rejects a fraudulent/invalid purchase request.
  Future<void> rejectPurchase(String txnId) async {
    await _db.rpc('reject_token_purchase', params: {'p_txn_id': txnId});
  }
}
