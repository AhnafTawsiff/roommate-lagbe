import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_logo.dart';
import '../../core/theme.dart';
import '../../core/theme_provider.dart';
import '../../core/token_service.dart';
import '../listings/listings_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _isLogin   = true;
  bool _isLoading = false;

  // 'landlord' = has a room, looking for a mate (gets 1 free listing)
  // 'seeker'   = looking for a room       (gets 12 free tokens)
  String _userType = 'landlord';

  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();
  final _nameCtrl  = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _formKey   = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _showErrorDialog(String message) {
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 22),
          const SizedBox(width: 8),
          Text('Registration Error',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black)),
        ]),
        content: Text(message,
            style: TextStyle(fontSize: 14,
                color: isDark ? Colors.white70 : Colors.grey[700])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.tealDark)),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final client = Supabase.instance.client;
      if (_isLogin) {
        await client.auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
        );
      } else {
        final phone    = _phoneCtrl.text.trim();
        final fullName = _nameCtrl.text.trim();
        final res = await client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
          data: {'full_name': fullName, 'phone': phone, 'user_type': _userType},
        );

        // Supabase silently logs in an existing email instead of throwing.
        // Detect this: an existing user has no new identities returned.
        final identities = res.user?.identities;
        if (identities != null && identities.isEmpty) {
          await client.auth.signOut();
          throw Exception('EMAIL_ALREADY_REGISTERED');
        }

        final userId = res.user?.id;
        if (userId == null) throw Exception('Signup failed. Please try again.');

        try {
          await TokenService.initializeNewUserProfile(
            userId:   userId,
            fullName: fullName,
            phone:    phone,
            userType: _userType,
          );
        } catch (profileErr) {
          await client.auth.signOut();
          rethrow;
        }
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ListingsScreen()),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      final raw = e.message.toLowerCase();
      String msg;
      if (raw.contains('email') && (raw.contains('registered') || raw.contains('taken') || raw.contains('already'))) {
        msg = 'This email address is already registered. Please sign in instead.';
      } else if (raw.contains('invalid') && raw.contains('email')) {
        msg = 'Please enter a valid email address.';
      } else if (raw.contains('password')) {
        msg = 'Password must be at least 6 characters.';
      } else {
        msg = e.message;
      }
      _showErrorDialog(msg);
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString().toLowerCase();
      String msg;
      if (raw.contains('email_already_registered')) {
        msg = 'This email address is already registered. Please sign in instead.';
      } else if (raw.contains('phone') || raw.contains('unique') || raw.contains('duplicate')) {
        msg = 'This mobile number is already registered. Each number can only be used for one account.';
      } else if (raw.contains('profiles_pkey') || raw.contains('primary key')) {
        msg = 'This email address is already registered. Please sign in instead.';
      } else {
        msg = e.toString().replaceAll('Exception: ', '');
      }
      _showErrorDialog(msg);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final themeMode = ref.watch(themeModeProvider);
    final isWide    = MediaQuery.of(context).size.width > 600;

    return Scaffold(
      backgroundColor: isDark ? AppColors.black : const Color(0xFFF0F5F3),
      body: Column(
        children: [
          _buildHeader(isDark, themeMode),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 480 : double.infinity),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 32 : 24, vertical: 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isLogin ? 'Welcome back' : 'Create account',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isLogin
                              ? 'Sign in to see listings'
                              : 'Join to post or find a room',
                          style: TextStyle(fontSize: 14,
                              color: isDark ? Colors.white38 : Colors.grey[600]),
                        ),
                        const SizedBox(height: 28),

                        // ── Signup-only fields ─────────────────────────────
                        if (!_isLogin) ...[
                          // User type selector
                          _UserTypePicker(
                            selected: _userType,
                            isDark: isDark,
                            onChanged: (v) => setState(() => _userType = v),
                          ),
                          const SizedBox(height: 18),

                          _Field(
                            controller: _nameCtrl,
                            label: 'Full name',
                            icon: Icons.person_outline,
                            isDark: isDark,
                            validator: (v) =>
                                v!.trim().isEmpty ? 'Enter your name' : null,
                          ),
                          const SizedBox(height: 14),

                          _Field(
                            controller: _phoneCtrl,
                            label: 'Mobile number (01XXXXXXXXX)',
                            icon: Icons.phone_outlined,
                            isDark: isDark,
                            keyboardType: TextInputType.phone,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Phone number is required';
                              }
                              final n = v.trim().replaceAll(RegExp(r'\s|-'), '');
                              if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(n)) {
                                return 'Enter a valid BD number (01XXXXXXXXX)';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        _Field(
                          controller: _emailCtrl,
                          label: 'Email',
                          icon: Icons.email_outlined,
                          isDark: isDark,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Email is required';
                            final ok = RegExp(
                                r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
                                .hasMatch(v);
                            return ok ? null : 'Enter a valid email address';
                          },
                        ),
                        const SizedBox(height: 14),
                        _Field(
                          controller: _passCtrl,
                          label: 'Password',
                          icon: Icons.lock_outline,
                          isDark: isDark,
                          obscure: true,
                          validator: (v) =>
                              (v?.length ?? 0) >= 6 ? null : 'Min 6 characters',
                        ),
                        const SizedBox(height: 28),

                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  isDark ? Colors.white : AppColors.tealDark,
                              foregroundColor:
                                  isDark ? Colors.black : Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? SizedBox(
                                    width: 20, height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: isDark
                                            ? Colors.black
                                            : Colors.white))
                                : Text(
                                    _isLogin ? 'Sign in' : 'Create account',
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _isLogin ? 'New here? ' : 'Already have an account? ',
                              style: TextStyle(
                                  color: isDark ? Colors.white38 : Colors.grey[600],
                                  fontSize: 14),
                            ),
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () => setState(() => _isLogin = !_isLogin),
                                child: Text(
                                  _isLogin ? 'Register' : 'Sign in',
                                  style: TextStyle(
                                      color: isDark
                                          ? Colors.white
                                          : AppColors.tealDark,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isDark, ThemeMode themeMode) {
    return Container(
      decoration: BoxDecoration(
        gradient: isDark
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF0B7B5E), Color(0xFF1FBF93)],
              ),
        color: isDark ? const Color(0xFF111111) : null,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(children: [
            const AppLogo(onDark: true, height: 28),
            const Spacer(),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  ref.read(themeModeProvider.notifier).toggle();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E1E1E)
                        : Colors.white.withAlpha(51),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: isDark
                            ? const Color(0xFF333333)
                            : Colors.white.withAlpha(115)),
                  ),
                  child: Row(children: [
                    Icon(isDark ? Icons.light_mode : Icons.dark_mode,
                        size: 13,
                        color: isDark ? Colors.white54 : Colors.white),
                    const SizedBox(width: 5),
                    Text(isDark ? 'Light' : 'Dark',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white54 : Colors.white)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── User type picker ──────────────────────────────────────────────────────────

class _UserTypePicker extends StatelessWidget {
  final String selected;
  final bool isDark;
  final ValueChanged<String> onChanged;
  const _UserTypePicker(
      {required this.selected, required this.isDark, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('I am…',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
              color: isDark ? Colors.white60 : Colors.grey[700])),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _TypeOption(
          label: 'Renting out a room',
          subtitle: '1 free listing',
          icon: Icons.home_outlined,
          value: 'landlord',
          selected: selected,
          isDark: isDark,
          onTap: () => onChanged('landlord'),
        )),
        const SizedBox(width: 10),
        Expanded(child: _TypeOption(
          label: 'Looking for a room',
          subtitle: '2 free contact reveals',
          icon: Icons.search,
          value: 'seeker',
          selected: selected,
          isDark: isDark,
          onTap: () => onChanged('seeker'),
        )),
      ]),
    ]);
  }
}

class _TypeOption extends StatelessWidget {
  final String label, subtitle, value, selected;
  final IconData icon;
  final bool isDark;
  final VoidCallback onTap;
  const _TypeOption({
    required this.label, required this.subtitle, required this.icon,
    required this.value, required this.selected, required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = value == selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: active
                ? (isDark
                    ? AppColors.tealDark.withAlpha(60)
                    : AppColors.tealDark.withAlpha(20))
                : (isDark ? AppColors.card : Colors.white),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? AppColors.tealDark
                  : (isDark ? AppColors.cardBorder : Colors.grey.shade200),
              width: active ? 1.5 : 1,
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon,
                size: 20,
                color: active ? AppColors.tealDark
                    : (isDark ? Colors.white38 : Colors.grey[500])),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w600,
                    color: active
                        ? AppColors.tealDark
                        : (isDark ? Colors.white38 : Colors.grey[500]))),
          ]),
        ),
      ),
    );
  }
}

// ── Text field ────────────────────────────────────────────────────────────────

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isDark, obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _Field({
    required this.controller, required this.label, required this.icon,
    required this.isDark, this.obscure = false, this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(color: isDark ? Colors.white : Colors.black, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
            color: isDark ? Colors.white38 : Colors.grey[600], fontSize: 14),
        prefixIcon: Icon(icon, size: 18,
            color: isDark ? Colors.white24 : Colors.grey[500]),
        filled: true,
        fillColor: isDark ? const Color(0xFF1A1A1A) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
                color: isDark ? const Color(0xFF2E2E2E) : Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
                color: isDark ? const Color(0xFF2E2E2E) : Colors.grey.shade200)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
                color: isDark ? Colors.white30 : AppColors.tealDark, width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red, width: 1)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.red, width: 1.5)),
      ),
    );
  }
}
