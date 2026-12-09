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

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your team email above, then tap Forgot Password.'),
        ),
      );
      return;
    }

    try {
      await ref.read(authControllerProvider.notifier).sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'If that team email is registered, a password reset link has been sent.',
            ),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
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
                      onPressed: _isSubmitting ? null : _forgotPassword,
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
