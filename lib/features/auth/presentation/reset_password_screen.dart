import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/jktiles_logo.dart';
import '../../../shared/widgets/navigation_back.dart';
import '../../../shared/widgets/terra_components.dart';
import '../data/auth_repository.dart';
import 'auth_providers.dart';

/// Native password-recovery screen launched directly when tapping a Firebase
/// Auth reset link from email on mobile devices (or navigating to `/reset-password`).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.rawUriOrCode,
  });

  final String rawUriOrCode;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  final _newPasswordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _verifying = false;
  bool _submitting = false;
  bool _obscure = true;
  bool _completed = false;
  String? _verifiedEmail;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final extracted = PreviewAuthRepository.extractResetCode(
      widget.rawUriOrCode,
    );
    _codeController = TextEditingController(text: extracted);
    if (extracted.isNotEmpty) {
      Future.microtask(_verifyCode);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _verifyCode() async {
    final codeInput = _codeController.text.trim();
    if (codeInput.isEmpty) {
      setState(() => _errorText = 'Paste the reset link or code from email.');
      return;
    }
    setState(() {
      _verifying = true;
      _errorText = null;
    });
    try {
      final email = await ref
          .read(authControllerProvider.notifier)
          .verifyPasswordResetCode(codeInput);
      if (mounted) {
        setState(() {
          _verifying = false;
          _verifiedEmail = email;
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _verifying = false;
          _errorText = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _verifying = false;
          _errorText = 'This reset link is invalid or has expired.';
        });
      }
    }
  }

  Future<void> _submitReset() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).confirmPasswordReset(
            linkOrCode: _codeController.text.trim(),
            newPassword: _newPasswordController.text,
          );
      if (mounted) {
        setState(() {
          _submitting = false;
          _completed = true;
        });
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = 'Could not update password. Request a new reset link.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;

    return TerraBackScope(
      fallbackRoute: AppConstants.loginRoute,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Account Recovery'),
          leading: const TerraBackButton(
            fallbackRoute: AppConstants.loginRoute,
            tooltip: 'Back to Sign In',
          ),
        ),
        body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.pageMargin),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Column(
                      children: [
                        const JKtilesLogo(size: 56, borderRadius: 14),
                        const SizedBox(height: AppConstants.gutterSm),
                        Text(
                          AppConfig.appName,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontFamily: TerraTypography.displayFont,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  TerraCard(
                    padding: const EdgeInsets.all(AppConstants.gutterXl),
                    child: _completed
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const TerraStatusPill(
                                label: 'Password Updated',
                                tone: TerraPillTone.success,
                                icon: Icons.check_circle_outline_rounded,
                              ),
                              const SizedBox(height: AppConstants.gutterMd),
                              Text(
                                'Ready to Sign In',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontFamily: TerraTypography.displayFont,
                                ),
                              ),
                              const SizedBox(height: AppConstants.gutterXs),
                              Text(
                                'Your password has been updated securely. Use your new password to sign in to ${AppConfig.appName}.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppConstants.gutterLg),
                              FilledButton.icon(
                                onPressed: () =>
                                    context.go(AppConstants.loginRoute),
                                icon: const Icon(Icons.login_rounded),
                                label: const Text('Go to Team Sign In'),
                              ),
                            ],
                          )
                        : _verifying
                        ? Column(
                            children: [
                              const CircularProgressIndicator(),
                              const SizedBox(height: AppConstants.gutterMd),
                              Text(
                                'Verifying Security Link...',
                                style: theme.textTheme.titleMedium,
                              ),
                            ],
                          )
                        : Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _verifiedEmail == null
                                      ? 'Verify Recovery Link'
                                      : 'Set New Password',
                                  style: theme.textTheme.headlineMedium?.copyWith(
                                    fontFamily: TerraTypography.displayFont,
                                  ),
                                ),
                                const SizedBox(height: AppConstants.gutterXs),
                                if (_verifiedEmail != null)
                                  Container(
                                    margin: const EdgeInsets.only(
                                      top: AppConstants.gutterXs,
                                      bottom: AppConstants.gutterMd,
                                    ),
                                    padding: const EdgeInsets.all(
                                      AppConstants.gutterSm,
                                    ),
                                    decoration: BoxDecoration(
                                      color: semantic.successContainer,
                                      borderRadius: BorderRadius.circular(
                                        AppConstants.radiusDefault,
                                      ),
                                    ),
                                    child: Text(
                                      'Verified account: $_verifiedEmail',
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        color: semantic.onSuccessContainer,
                                      ),
                                    ),
                                  ),
                                if (_errorText != null) ...[
                                  Container(
                                    margin: const EdgeInsets.only(
                                      bottom: AppConstants.gutterMd,
                                    ),
                                    padding: const EdgeInsets.all(
                                      AppConstants.gutterMd,
                                    ),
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
                                ],
                                if (_verifiedEmail == null) ...[
                                  TextFormField(
                                    controller: _codeController,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Reset Link or Code',
                                      hintText: 'Paste recovery link or code',
                                    ),
                                  ),
                                  const SizedBox(height: AppConstants.gutterMd),
                                  FilledButton.icon(
                                    onPressed: _verifyCode,
                                    icon: const Icon(Icons.verified_outlined),
                                    label: const Text('Verify Link / Code'),
                                  ),
                                ] else ...[
                                  TextFormField(
                                    controller: _newPasswordController,
                                    obscureText: _obscure,
                                    decoration: InputDecoration(
                                      labelText: 'New Password *',
                                      helperText:
                                          'At least 8 characters with letters & numbers',
                                      suffixIcon: IconButton(
                                        onPressed: () => setState(
                                          () => _obscure = !_obscure,
                                        ),
                                        icon: Icon(
                                          _obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                    ),
                                    validator: (val) {
                                      final p = val ?? '';
                                      final ok =
                                          p.length >= 8 &&
                                          RegExp(r'[A-Za-z]').hasMatch(p) &&
                                          RegExp(r'[0-9]').hasMatch(p);
                                      if (!ok) {
                                        return 'Use 8+ chars with letters & numbers';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppConstants.gutterSm),
                                  TextFormField(
                                    controller: _confirmController,
                                    obscureText: _obscure,
                                    decoration: const InputDecoration(
                                      labelText: 'Confirm New Password *',
                                    ),
                                    validator: (val) {
                                      if (val != _newPasswordController.text) {
                                        return 'Passwords do not match';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: AppConstants.gutterLg),
                                  FilledButton.icon(
                                    onPressed: _submitting ? null : _submitReset,
                                    icon: _submitting
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator
                                                .adaptive(strokeWidth: 2),
                                          )
                                        : const Icon(Icons.lock_reset_rounded),
                                    label: Text(
                                      _submitting
                                          ? 'Updating Password...'
                                          : 'Update Password',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                  ),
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
