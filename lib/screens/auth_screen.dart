import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../services/account_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/phone_utils.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_text_field.dart';
import '../widgets/logo.dart';
import '../widgets/pill_button.dart';

enum AuthMode { signin, signup, reset }

/// Phone + password sign-in, sign-up and (demo-grade) password reset through
/// the Supabase edge function.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _phone = TextEditingController(text: '+212');
  final TextEditingController _password = TextEditingController();
  AuthMode _mode = AuthMode.signin;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  Future<void> _submit() async {
    final account = context.read<AccountService>();
    final phone = normalizePhone(_phone.text);
    final password = _password.text;

    if (!isValidPhone(phone)) {
      setState(() => _error = context.tr('auth.invalidPhone'));
      return;
    }
    if (password.length < 6) {
      setState(() => _error = context.tr('auth.shortPassword'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_mode == AuthMode.reset) {
        await account.resetPassword(phone, password);
        if (!mounted) {
          return;
        }
        setState(() {
          _loading = false;
          _password.clear();
          _mode = AuthMode.signin;
        });
        await showMessageDialog(
          context,
          title: context.tr('auth.resetDoneTitle'),
          message: context.tr('auth.resetDoneBody'),
          okLabel: 'OK',
        );
        return;
      }

      final response = _mode == AuthMode.signup
          ? await account.signUp(phone, password)
          : await account.signIn(phone, password);
      if (!mounted) {
        return;
      }
      setState(() => _loading = false);
      if (_mode == AuthMode.signup && response.session == null) {
        setState(() {
          _error = 'Turn OFF "Confirm phone" in Supabase (Auth → Phone), '
              'then try again.';
        });
      }
      // On success the auth stream flips the root gate to the main app.
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = isNetworkError(e)
            ? context.tr('auth.networkError')
            : describeError(e);
      });
    }
  }

  void _go(AuthMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      if (mode != AuthMode.reset) {
        _password.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final subtitle = switch (_mode) {
      AuthMode.signin => context.t('auth.subtitle.signin'),
      AuthMode.signup => context.t('auth.subtitle.signup'),
      AuthMode.reset => context.t('auth.subtitle.reset'),
    };
    final buttonLabel = switch (_mode) {
      AuthMode.signin => context.t('auth.signin'),
      AuthMode.signup => context.t('auth.signup'),
      AuthMode.reset => context.t('auth.reset'),
    };
    final error = _error;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.page + 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: Spacing.xl),
                    Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: softShadow(c, strength: context.isDark ? 0 : 1.5),
                        ),
                        child: const Logo(size: 76),
                      ),
                    ),
                    const SizedBox(height: Spacing.xl),
                    Text(
                      'DriverGuard',
                      textAlign: TextAlign.center,
                      style: AppText.h1.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: Spacing.sm),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        subtitle,
                        key: ValueKey(_mode),
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(color: c.textSecondary),
                      ),
                    ),
                    const SizedBox(height: Spacing.xxl),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(Radii.lg),
                      ),
                      child: Column(
                        children: [
                          AppTextField(
                            controller: _phone,
                            hint: '+212600000000',
                            icon: Ionicons.callOutline,
                            keyboardType: TextInputType.phone,
                            fontSize: 17,
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => _clearError(),
                          ),
                          const SizedBox(height: Spacing.sm + 2),
                          AppTextField(
                            controller: _password,
                            hint: _mode == AuthMode.reset
                                ? context.t('auth.newPassword')
                                : context.t('auth.password'),
                            icon: Ionicons.lockClosedOutline,
                            obscureText: true,
                            fontSize: 17,
                            textInputAction: TextInputAction.done,
                            onChanged: (_) => _clearError(),
                            onSubmitted: (_) => _loading ? null : _submit(),
                          ),
                        ],
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: error == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: Spacing.md),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: c.dangerSoft,
                                  borderRadius: BorderRadius.circular(Radii.md),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 1),
                                      child: Icon(
                                        Ionicons.alertCircle,
                                        size: 17,
                                        color: c.danger,
                                      ),
                                    ),
                                    const SizedBox(width: Spacing.sm),
                                    Expanded(
                                      child: Text(
                                        error,
                                        style: AppText.caption.copyWith(
                                          color: c.danger,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: Spacing.xl),
                    PillButton(
                      label: buttonLabel,
                      loading: _loading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: Spacing.md),
                    if (_mode == AuthMode.signin) ...[
                      PillButton(
                        label: context.t('auth.createLink'),
                        variant: PillVariant.ghost,
                        onPressed: () => _go(AuthMode.signup),
                      ),
                      PillButton(
                        label: context.t('auth.forgot'),
                        variant: PillVariant.ghost,
                        onPressed: () => _go(AuthMode.reset),
                      ),
                    ] else
                      PillButton(
                        label: context.t('auth.backToSignin'),
                        variant: PillVariant.ghost,
                        onPressed: () => _go(AuthMode.signin),
                      ),
                    const SizedBox(height: Spacing.lg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
