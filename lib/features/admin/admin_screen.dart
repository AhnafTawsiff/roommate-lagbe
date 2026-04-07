import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../core/token_service.dart';

const String _adminEmail = 'ahnaftausif256@gmail.com';

bool get isAdminUser {
  final email = Supabase.instance.client.auth.currentUser?.email;
  return email == _adminEmail;
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Map<String, dynamic>> _pending = [];
  bool _loading = true;
  final _svc = TokenService();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _svc.getPendingPurchases();
      if (mounted) setState(() { _pending = data; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: ${e.toString().replaceAll('Exception: ', '')}');
      }
    }
  }

  Future<void> _approve(String txnId, int tokens, String name) async {
    final ok = await _confirm('Approve ৳ payment?\nCredit $tokens tokens to $name?');
    if (!ok) return;
    try {
      await _svc.approvePurchase(txnId);
      _snack('Approved — $tokens tokens credited to $name', success: true);
      await _load();
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> _reject(String txnId, String name) async {
    final ok = await _confirm('Reject this payment from $name?\nThis cannot be undone.');
    if (!ok) return;
    try {
      await _svc.rejectPurchase(txnId);
      _snack('Rejected and removed');
      await _load();
    } catch (e) {
      _snack(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<bool> _confirm(String msg) async {
    return await showDialog<bool>(
      context: context,
      builder: (_) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? AppColors.card : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(msg,
              style: TextStyle(color: isDark ? Colors.white : Colors.black)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Yes', style: TextStyle(color: AppColors.tealDark,
                    fontWeight: FontWeight.w700))),
          ],
        );
      },
    ) ?? false;
  }

  void _snack(String msg, {bool success = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? Colors.green[700] : Colors.red[700],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.black : const Color(0xFFF0F5FF),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF111111) : AppColors.tealDark,
        foregroundColor: Colors.white,
        title: const Text('Admin — Pending Payments',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(
              color: isDark ? Colors.white : AppColors.tealDark))
          : _pending.isEmpty
              ? Center(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.check_circle_outline, size: 56,
                        color: isDark ? Colors.white24 : Colors.grey[300]),
                    const SizedBox(height: 12),
                    Text('No pending payments', style: TextStyle(fontSize: 15,
                        color: isDark ? Colors.white38 : Colors.grey[500])),
                  ]),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _pending.length,
                    itemBuilder: (_, i) => _PendingCard(
                      item: _pending[i],
                      isDark: isDark,
                      onApprove: () => _approve(
                        _pending[i]['id'] as String,
                        _pending[i]['amount'] as int,
                        _pending[i]['full_name'] as String? ?? 'User',
                      ),
                      onReject: () => _reject(
                        _pending[i]['id'] as String,
                        _pending[i]['full_name'] as String? ?? 'User',
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool isDark;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PendingCard({
    required this.item, required this.isDark,
    required this.onApprove, required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final name     = item['full_name'] as String? ?? 'Unknown';
    final tokens   = item['amount'] as int? ?? 0;
    final priceTk  = item['price_tk'] as int? ?? 0;
    final txnRef   = item['reference'] as String? ?? '—';
    final rawDate  = item['created_at'];
    final date     = rawDate != null
        ? DateTime.tryParse(rawDate.toString())?.toLocal()
        : null;
    final dateStr  = date != null
        ? '${date.day}/${date.month}/${date.year}  ${date.hour}:${date.minute.toString().padLeft(2, '0')}'
        : '—';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.card : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Name + date
        Row(children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: isDark ? AppColors.surface : AppColors.mintBg,
            child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14,
                    color: isDark ? Colors.white54 : AppColors.tealDark)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14,
                color: isDark ? Colors.white : Colors.black)),
            Text(dateStr, style: TextStyle(fontSize: 11,
                color: isDark ? Colors.white38 : Colors.grey[500])),
          ])),
          // Amount badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.green.withAlpha(isDark ? 40 : 20),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('৳$priceTk → $tokens tokens',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                    color: Colors.green)),
          ),
        ]),
        const SizedBox(height: 12),
        // TxnID
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? AppColors.cardBorder : Colors.grey.shade200),
          ),
          child: Row(children: [
            Icon(Icons.confirmation_number_outlined, size: 14,
                color: isDark ? Colors.white38 : Colors.grey[500]),
            const SizedBox(width: 8),
            Expanded(child: Text('TxnID: $txnRef',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : Colors.black87,
                    letterSpacing: 0.3))),
          ]),
        ),
        const SizedBox(height: 14),
        // Action buttons
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onReject,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red[400],
                side: BorderSide(color: Colors.red.withAlpha(100)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: onApprove,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.tealDark,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              child: const Text('Approve & Credit Tokens',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ]),
    );
  }
}
