import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../shared/widgets/jktiles_logo.dart';
import '../../../shared/widgets/terra_components.dart';
import 'auth_providers.dart';

/// Mandatory invite-only team login screen shown when unauthenticated.
///
/// Self-registration and guest access are intentionally omitted: only accounts
/// provisioned by a JK Tiles Co. Admin can authenticate.
class TeamLoginScreen extends ConsumerStatefulWidget {
  const TeamLoginScreen({super.key});

  @override
  ConsumerState<TeamLoginScreen> createState() => _TeamLoginScreenState();
}

class _TeamLoginScreenState extends ConsumerState<TeamLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.message;
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = 'Unable to sign in right now. Please try again.';
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _openPasswordRecoverySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PasswordRecoverySheet(
        initialEmail: _emailController.text.trim(),
        onEmailResetCompleted: (email) {
          _emailController.text = email;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.pageMargin),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Responsive.sizeClassOf(context) == ScreenSizeClass.compact
                  ? _buildLoginContent(theme, colorScheme)
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppConstants.gutterLg,
                      ),
                      child: _buildLoginContent(theme, colorScheme),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginContent(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              const JKtilesLogo(size: 72, borderRadius: 18),
              const SizedBox(height: AppConstants.gutterMd),
              Text(
                AppConfig.appName,
                style: theme.textTheme.displayMedium?.copyWith(
                  fontFamily: TerraTypography.displayFont,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppConstants.gutterXs),
              const TerraStatusPill(
                label: 'Salesmen & Team Portal',
                tone: TerraPillTone.neutral,
                icon: Icons.lock_outline_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppConstants.gutterXl),
        TerraCard(
          padding: const EdgeInsets.all(AppConstants.gutterXl),
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Team Sign In',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontFamily: TerraTypography.displayFont,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterXs),
                  Text(
                    'Sign in with the email and password issued by your company Admin.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Team Email ID',
                      hintText: 'salesman@company.com',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                    validator: (val) {
                      final trimmed = val?.trim() ?? '';
                      if (trimmed.isEmpty || !trimmed.contains('@')) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppConstants.gutterMd),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.key_outlined),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Show password'
                            : 'Hide password',
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if ((val ?? '').isEmpty) {
                        return 'Enter your password';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppConstants.gutterXs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isSubmitting ? null : _openPasswordRecoverySheet,
                      child: const Text('Forgot Password?'),
                    ),
                  ),
                  if (_errorText != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppConstants.gutterMd),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(
                          AppConstants.radiusDefault,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.gpp_bad_outlined,
                            size: 18,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: AppConstants.gutterSm),
                          Expanded(
                            child: Text(
                              _errorText!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppConstants.gutterMd),
                  ],
                  FilledButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator.adaptive(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.login_rounded),
                    label: Text(_isSubmitting ? 'Verifying...' : 'Sign In'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppConstants.gutterMd),
        TerraCard(
          tone: TerraCardTone.container,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppConstants.gutterSm),
              Expanded(
                child: Text(
                  'Internal Company App: Self-registration and guest browsing are disabled. Ask JK Tiles Co. Admin to set up your salesman or team login.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _RecoveryTab { sendEmail, pasteLink }

class _PasswordRecoverySheet extends ConsumerStatefulWidget {
  const _PasswordRecoverySheet({
    required this.initialEmail,
    required this.onEmailResetCompleted,
  });

  final String initialEmail;
  final ValueChanged<String> onEmailResetCompleted;

  @override
  ConsumerState<_PasswordRecoverySheet> createState() =>
      _PasswordRecoverySheetState();
}

class _PasswordRecoverySheetState
    extends ConsumerState<_PasswordRecoverySheet> {
  late final TextEditingController _emailController;
  final _linkOrCodeController = TextEditingController();
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();

  _RecoveryTab _tab = _RecoveryTab.sendEmail;
  bool _busy = false;
  bool _emailSent = false;
  String? _verifiedEmail;
  bool _obscurePass = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _linkOrCodeController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _sendEmail() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorText = 'Enter a valid team email address.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).sendPasswordReset(email);
      if (mounted) {
        setState(() {
          _busy = false;
          _emailSent = true;
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.message;
        });
      }
    }
  }

  Future<void> _verifyLinkOrCode() async {
    final raw = _linkOrCodeController.text.trim();
    if (raw.isEmpty) {
      setState(() => _errorText = 'Paste the reset link or code from your email.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final email = await ref
          .read(authControllerProvider.notifier)
          .verifyPasswordResetCode(raw);
      if (mounted) {
        setState(() {
          _busy = false;
          _verifiedEmail = email;
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = 'Invalid or expired reset link/code.';
        });
      }
    }
  }

  Future<void> _confirmReset() async {
    final p1 = _newPassController.text;
    final p2 = _confirmPassController.text;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(p1);
    final hasDigit = RegExp(r'[0-9]').hasMatch(p1);
    if (p1.length < 8 || !hasLetter || !hasDigit) {
      setState(
        () => _errorText =
            'Password must be at least 8 characters with letters and numbers.',
      );
      return;
    }
    if (p1 != p2) {
      setState(() => _errorText = 'Passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).confirmPasswordReset(
            linkOrCode: _linkOrCodeController.text.trim(),
            newPassword: p1,
          );
      if (_verifiedEmail != null && _verifiedEmail!.isNotEmpty) {
        widget.onEmailResetCompleted(_verifiedEmail!);
      }
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password reset successful. Sign in with your new password.'),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.pageMargin,
        0,
        AppConstants.pageMargin,
        AppConstants.gutterLg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Password Recovery',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontFamily: TerraTypography.displayFont,
              ),
            ),
            const SizedBox(height: AppConstants.gutterXs),
            Text(
              'Request a reset link or complete password reset directly inside the app.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            SegmentedButton<_RecoveryTab>(
              segments: const [
                ButtonSegment(
                  value: _RecoveryTab.sendEmail,
                  label: Text('Send Reset Email'),
                ),
                ButtonSegment(
                  value: _RecoveryTab.pasteLink,
                  label: Text('Use Link / Code'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (sel) => setState(() {
                _tab = sel.first;
                _errorText = null;
              }),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            if (_errorText != null) ...[
              Container(
                padding: const EdgeInsets.all(AppConstants.gutterMd),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(
                    AppConstants.radiusDefault,
                  ),
                ),
                child: Text(
                  _errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
            ],
            if (_tab == _RecoveryTab.sendEmail) ...[
              if (_emailSent) ...[
                const TerraStatusPill(
                  label: 'Reset Link Sent',
                  tone: TerraPillTone.success,
                  icon: Icons.mark_email_read_outlined,
                ),
                const SizedBox(height: AppConstants.gutterSm),
                Text(
                  'If this team email is active, check your inbox (and spam folder) and open the JK Tiles Co. recovery link — or paste the link/code under "Use Link / Code".',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                OutlinedButton(
                  onPressed: () => setState(() => _tab = _RecoveryTab.pasteLink),
                  child: const Text('Reset In App With Link / Code'),
                ),
              ] else ...[
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Registered Team Email ID',
                    hintText: 'salesman@company.com',
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                FilledButton.icon(
                  onPressed: _busy ? null : _sendEmail,
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(_busy ? 'Sending...' : 'Send Reset Link'),
                ),
              ],
            ] else ...[
              if (_verifiedEmail == null) ...[
                TextField(
                  controller: _linkOrCodeController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Email Reset Link or Code',
                    hintText: 'Paste https://jktiles-app-2026.web.app/... or code',
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                FilledButton.icon(
                  onPressed: _busy ? null : _verifyLinkOrCode,
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: Text(_busy ? 'Verifying...' : 'Verify Link / Code'),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(AppConstants.gutterSm),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(
                      AppConstants.radiusDefault,
                    ),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Text(
                    'Verified account: $_verifiedEmail',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                TextField(
                  controller: _newPassController,
                  obscureText: _obscurePass,
                  decoration: InputDecoration(
                    labelText: 'New Password (8+ chars)',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePass = !_obscurePass),
                      icon: Icon(
                        _obscurePass
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppConstants.gutterSm),
                TextField(
                  controller: _confirmPassController,
                  obscureText: _obscurePass,
                  decoration: const InputDecoration(
                    labelText: 'Confirm New Password',
                  ),
                ),
                const SizedBox(height: AppConstants.gutterMd),
                FilledButton.icon(
                  onPressed: _busy ? null : _confirmReset,
                  icon: const Icon(Icons.lock_reset_rounded, size: 18),
                  label: Text(_busy ? 'Updating...' : 'Update Password'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
