import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_logo.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/token_service.dart';

class BuyTokensScreen extends StatefulWidget {
  final int currentBalance;
  const BuyTokensScreen({super.key, required this.currentBalance});

  @override
  State<BuyTokensScreen> createState() => _BuyTokensScreenState();
}

class _BuyTokensScreenState extends State<BuyTokensScreen> {
  TokenPack? _selected;
  final _txnCtrl = TextEditingController();
  bool _loading = false;
  int _balance = 0;

  @override
  void initState() {
    super.initState();
    _balance = widget.currentBalance;
  }

  @override
  void dispose() {
    _txnCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmPurchase() async {
    if (_selected == null) return;
    final txnId = _txnCtrl.text.trim();
    if (txnId.isEmpty) {
      _snack('Enter your bKash Transaction ID');
      return;
    }

    setState(() => _loading = true);
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) { _snack('Not logged in'); return; }
      final pack = _selected!;
      await TokenService().submitPurchaseRequest(
        userId:     userId,
        tokens:     pack.tokens,
        priceTk:    pack.priceTk,
        bkashTxnId: txnId,
      );
      if (!mounted) return;
      _txnCtrl.clear();
      setState(() { _selected = null; _loading = false; });
      _showSubmittedDialog(pack);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack(e.toString().replaceAll('Exception: ', ''));
    }
  }

  void _showSubmittedDialog(TokenPack pack) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: isDark ? AppColors.card : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 24),
          const SizedBox(width: 10),
          Text('Payment Submitted!',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black)),
        ]),
        content: Text(
          'Your payment of ৳${pack.priceTk} has been submitted.\n\n'
          'We will verify your bKash transaction and credit ${pack.tokens} tokens '
          'to your account within a few hours.',
          style: TextStyle(fontSize: 13,
              color: isDark ? Colors.white70 : Colors.grey[700])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK', style: TextStyle(color: AppColors.tealDark,
                fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _snack(String msg, {bool success = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? Colors.green[700] : Colors.red[700],
      duration: Duration(seconds: success ? 3 : 4),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.black : const Color(0xFFF0F5F3),
      body: Column(children: [
        // ── Header ──────────────────────────────────────────────────────────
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
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 14),
              child: Row(children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(_balance),
                  ),
                ),
                const AppLogo(onDark: true, height: 26),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(40),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withAlpha(80)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.toll, size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text('$_balance tokens',
                        style: const TextStyle(color: Colors.white,
                            fontSize: 13, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ]),
            ),
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Token pricing info
                _SectionHeader('What are tokens?', isDark),
                const SizedBox(height: 10),
                _InfoCard(isDark: isDark, rows: const [
                  _InfoRow(Icons.post_add,     'Post a listing',        '40 tokens\n(1st listing always free)'),
                  _InfoRow(Icons.phone_locked, 'Reveal a contact',      '3 tokens\n(first 2 always free)'),
                ]),
                const SizedBox(height: 24),

                // Pack selection
                _SectionHeader('Choose a pack', isDark),
                const SizedBox(height: 10),
                ...tokenPacks.map((pack) => _PackTile(
                  pack: pack, selected: _selected == pack,
                  isDark: isDark,
                  onTap: () => setState(() => _selected = pack),
                )),
                const SizedBox(height: 24),

                // Payment instructions + TxnID field — shown after pack selected
                if (_selected != null) ...[
                  _SectionHeader('How to pay', isDark),
                  const SizedBox(height: 10),
                  _PayInstructions(pack: _selected!, isDark: isDark),
                  const SizedBox(height: 16),
                  _SectionHeader('Enter Transaction ID', isDark),
                  const SizedBox(height: 8),
                  _TxnField(controller: _txnCtrl, isDark: isDark),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _confirmPurchase,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : AppColors.tealDark,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      child: _loading
                          ? SizedBox(width: 20, height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2,
                                  color: isDark ? Colors.black : Colors.white))
                          : Text("Submit Payment — ${_selected!.tokens} Tokens",
                              style: const TextStyle(fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Tokens will be credited after we verify your bKash payment. '
                    'Usually within a few hours.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11,
                        color: isDark ? Colors.white30 : Colors.grey[500]),
                  ),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String text; final bool isDark;
  const _SectionHeader(this.text, this.isDark);
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
          color: isDark ? Colors.white70 : Colors.grey[700]));
}

class _InfoRow {
  final IconData icon; final String label, cost;
  const _InfoRow(this.icon, this.label, this.cost);
}

class _InfoCard extends StatelessWidget {
  final bool isDark; final List<_InfoRow> rows;
  const _InfoCard({required this.isDark, required this.rows});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.card : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: Column(children: rows.asMap().entries.map((e) {
        final isLast = e.key == rows.length - 1;
        final row = e.value;
        return Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.tealDark.withAlpha(isDark ? 40 : 20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(row.icon, color: AppColors.tealDark, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(row.label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black))),
              Text(row.cost, textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white54 : AppColors.tealDark)),
            ]),
          ),
          if (!isLast) Divider(height: 1,
              color: isDark ? AppColors.divider : Colors.grey.shade100),
        ]);
      }).toList()),
    );
  }
}

class _PackTile extends StatelessWidget {
  final TokenPack pack; final bool selected, isDark; final VoidCallback onTap;
  const _PackTile({required this.pack, required this.selected,
      required this.isDark, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? AppColors.tealDark.withAlpha(60) : AppColors.tealDark.withAlpha(20))
                : (isDark ? AppColors.card : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.tealDark
                  : (isDark ? AppColors.cardBorder : Colors.grey.shade200),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.tealDark.withAlpha(isDark ? 80 : 30)
                    : (isDark ? AppColors.surface : Colors.grey.shade100),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(child: Text('${pack.tokens}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                      color: selected ? AppColors.tealDark
                          : (isDark ? Colors.white54 : Colors.grey[600])))),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${pack.label} Pack',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black)),
              Text('${pack.tokens} tokens',
                  style: TextStyle(fontSize: 12,
                      color: isDark ? Colors.white38 : Colors.grey[500])),
            ])),
            Text('৳${pack.priceTk}',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                    color: selected ? AppColors.tealDark
                        : (isDark ? Colors.white : Colors.black))),
            if (selected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_circle, color: AppColors.tealDark, size: 20),
            ],
          ]),
        ),
      ),
    );
  }
}

class _PayInstructions extends StatelessWidget {
  final TokenPack pack; final bool isDark;
  const _PayInstructions({required this.pack, required this.isDark});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.card : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2136E).withAlpha(60)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFE2136E).withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.account_balance_wallet,
                color: Color(0xFFE2136E), size: 18),
          ),
          const SizedBox(width: 10),
          const Text('bKash Payment',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                  color: Color(0xFFE2136E))),
        ]),
        const SizedBox(height: 14),
        _Step(number: '1', text: 'Open bKash app → Send Money', isDark: isDark),
        _Step(number: '2', text: 'Send ৳${pack.priceTk} to:', isDark: isDark),
        _BkashNumberRow(isDark: isDark),
        _Step(number: '3', text: 'Write your email in the reference/note field', isDark: isDark),
        _Step(number: '4', text: 'Copy the Transaction ID and paste it below', isDark: isDark),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  final String number, text; final bool isDark;
  const _Step({required this.number, required this.text, required this.isDark});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 20, height: 20,
          decoration: const BoxDecoration(color: Color(0xFFE2136E), shape: BoxShape.circle),
          child: Center(child: Text(number,
              style: const TextStyle(color: Colors.white, fontSize: 11,
                  fontWeight: FontWeight.w800))),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text,
            style: TextStyle(fontSize: 13,
                color: isDark ? Colors.white70 : Colors.grey[700]))),
      ]),
    );
  }
}

class _BkashNumberRow extends StatelessWidget {
  final bool isDark;
  const _BkashNumberRow({required this.isDark});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 30, bottom: 8),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFE2136E).withAlpha(15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2136E).withAlpha(60)),
          ),
          child: Text(
            '${AppConfig.bkashNumber}  (${AppConfig.bkashType})',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                color: Color(0xFFE2136E), letterSpacing: 0.5),
          ),
        ),
        const SizedBox(width: 8),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: AppConfig.bkashNumber));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Number copied'),
                duration: Duration(seconds: 1),
              ));
            },
            child: Icon(Icons.copy, size: 16,
                color: isDark ? Colors.white38 : Colors.grey[500]),
          ),
        ),
      ]),
    );
  }
}

class _TxnField extends StatelessWidget {
  final TextEditingController controller; final bool isDark;
  const _TxnField({required this.controller, required this.isDark});
  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      style: TextStyle(color: isDark ? Colors.white : Colors.black, fontSize: 14),
      decoration: InputDecoration(
        hintText: 'e.g. 8N309ABCDE',
        hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.grey[400], fontSize: 14),
        prefixIcon: const Icon(Icons.confirmation_number_outlined, size: 18),
        filled: true,
        fillColor: isDark ? AppColors.surface : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isDark ? AppColors.cardBorder : Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isDark ? AppColors.cardBorder : Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: isDark ? Colors.white30 : AppColors.tealDark, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}
