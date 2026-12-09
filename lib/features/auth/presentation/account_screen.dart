import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../../../shared/widgets/terra_components.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';

/// Team Member & Admin Account screen connected to Firebase Auth & Firestore.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _runAuthAction(Future<void> Function() action) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await action();
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Authentication failed. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || !email.contains('@') || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your team email and password.'),
        ),
      );
      return;
    }

    await _runAuthAction(() async {
      await ref.read(authControllerProvider.notifier).signIn(
            email: email,
            password: password,
          );
    });
  }

  Future<void> _openChangePasswordDialog(BuildContext context) async {
    final currentController = TextEditingController();
    final nextController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final changed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) {
        var saving = false;
        String? err;
        return StatefulBuilder(
          builder: (dlgCtx, setDlgState) => AlertDialog(
            title: const Text('Update Password'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Current Password',
                    ),
                    validator: (v) =>
                        (v ?? '').isEmpty ? 'Current password required' : null,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  TextFormField(
                    controller: nextController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New Password (8+ chars)',
                    ),
                    validator: (v) => (v ?? '').length < 8
                        ? 'Use at least 8 characters'
                        : null,
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  TextFormField(
                    controller: confirmController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm New Password',
                    ),
                    validator: (v) => v != nextController.text
                        ? 'Passwords do not match'
                        : null,
                  ),
                  if (err != null) ...[
                    const SizedBox(height: AppConstants.gutterSm),
                    Text(
                      err!,
                      style: Theme.of(dlgCtx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(dlgCtx).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(dlgCtx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDlgState(() {
                          saving = true;
                          err = null;
                        });
                        try {
                          await ref
                              .read(authControllerProvider.notifier)
                              .changeOwnPassword(
                                currentPassword: currentController.text,
                                newPassword: nextController.text,
                              );
                          if (dlgCtx.mounted) Navigator.of(dlgCtx).pop(true);
                        } on AppException catch (e) {
                          setDlgState(() {
                            saving = false;
                            err = e.message;
                          });
                        }
                      },
                child: Text(saving ? 'Updating...' : 'Save Password'),
              ),
            ],
          ),
        );
      },
    );

    currentController.dispose();
    nextController.dispose();
    confirmController.dispose();

    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated securely')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final user = ref.watch(authControllerProvider);
    final isDark = theme.brightness == Brightness.dark;
    final firebaseConnected = isFirebaseAvailable;

    return AdaptiveScaffold(
      title: 'Account & Role',
      actions: [
        IconButton(
          tooltip: 'Foundation Diagnostics',
          icon: const Icon(Icons.info_outline_rounded),
          onPressed: () => context.push(AppConstants.statusRoute),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TerraCard(
            tone: TerraCardTone.container,
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(
                firebaseConnected
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_off_rounded,
                color: colorScheme.primary,
              ),
              title: Text(
                firebaseConnected
                    ? 'Firebase Cloud Connected'
                    : 'Cloud Sync: Preview Mode',
              ),
              subtitle: Text(
                firebaseConnected
                    ? 'Synced with jktiles-app-2026 (Company Team Access).'
                    : 'Running with local catalog & session auth.',
              ),
              trailing: TerraStatusPill(
                label: firebaseConnected ? 'Live' : 'Offline',
                tone: firebaseConnected
                    ? TerraPillTone.success
                    : TerraPillTone.warning,
              ),
            ),
          ),
          const SizedBox(height: AppConstants.gutterLg),
          if (user != null) ...[
            if (user.mustChangePassword) ...[
              TerraCard(
                tone: TerraCardTone.container,
                child: Row(
                  children: [
                    Icon(Icons.lock_reset_rounded, color: colorScheme.primary),
                    const SizedBox(width: AppConstants.gutterSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Temporary Password Active',
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            'Set a personal password for your account security.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openChangePasswordDialog(context),
                      child: const Text('Update'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
            ],
            TerraCard(
              tone: TerraCardTone.secondary,
              padding: const EdgeInsets.all(AppConstants.gutterXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                        child: Icon(
                          user.isDealer
                              ? Icons.business_center_rounded
                              : Icons.badge_rounded,
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterLg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              style: theme.textTheme.headlineMedium,
                            ),
                            Text(
                              user.email.isEmpty
                                  ? 'Preview Session'
                                  : user.email,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  Wrap(
                    spacing: AppConstants.gutterSm,
                    runSpacing: AppConstants.gutterSm,
                    children: [
                      TerraStatusPill(
                        label: user.role.label,
                        tone: user.isDealer
                            ? TerraPillTone.tertiary
                            : TerraPillTone.neutral,
                        icon: Icons.verified_user_outlined,
                      ),
                      if (user.isAdmin)
                        const TerraStatusPill(
                          label: 'Admin',
                          tone: TerraPillTone.success,
                          icon: Icons.admin_panel_settings_outlined,
                        ),
                      if (user.salesmanCode != null &&
                          user.salesmanCode!.isNotEmpty)
                        TerraMonoBadge(text: user.salesmanCode!),
                      if (user.companyName != null &&
                          user.companyName!.isNotEmpty)
                        TerraStatusPill(
                          label: user.companyName!,
                          tone: TerraPillTone.neutral,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  Text(
                    user.isDealer
                        ? 'Company team / trade pricing is active across the Catalog, Calculator, and Inquiry screens.'
                        : 'Showroom MRP pricing and live Salesmen Ledger access are active.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  Row(
                    children: [
                      if (!firebaseConnected) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              ref
                                  .read(authControllerProvider.notifier)
                                  .enterPreviewRole(
                                    user.isDealer
                                        ? UserRole.customer
                                        : UserRole.dealer,
                                  );
                            },
                            child: Text(
                              user.isDealer
                                  ? 'Switch to Customer'
                                  : 'Switch to Dealer',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                      ] else ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () => _openChangePasswordDialog(context),
                            icon: const Icon(Icons.key_outlined, size: 16),
                            label: const Text('Password'),
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: _isSubmitting
                              ? null
                              : () => _runAuthAction(
                                    () => ref
                                        .read(authControllerProvider.notifier)
                                        .signOut(),
                                  ),
                          child: const Text('Sign Out'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            TerraCard(
              padding: const EdgeInsets.all(AppConstants.gutterXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Team Sign In',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppConstants.gutterXs),
                  Text(
                    'Accounts are created exclusively by JK Tiles Co. Admin.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: AppConstants.gutterLg),
                  FilledButton(
                    onPressed: _isSubmitting ? null : _submitAuth,
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator.adaptive(
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Sign In'),
                  ),
                  if (!firebaseConnected) ...[
                    const SizedBox(height: AppConstants.gutterMd),
                    const Divider(),
                    const SizedBox(height: AppConstants.gutterMd),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .enterPreviewRole(UserRole.salesman),
                            child: const Text('Salesman Preview'),
                          ),
                        ),
                        const SizedBox(width: AppConstants.gutterSm),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .enterPreviewRole(UserRole.dealer),
                            child: const Text('Dealer Preview'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppConstants.gutterLg),
          if (user?.isAdmin ?? false) ...[
            TerraCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(
                  Icons.manage_accounts_rounded,
                  color: colorScheme.primary,
                ),
                title: const Text('Team & Salesman Logins'),
                subtitle: const Text(
                  'Create salesman/team accounts & manage login access',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(AppConstants.adminTeamRoute),
              ),
            ),
            const SizedBox(height: AppConstants.gutterMd),
            TerraCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(
                  Icons.edit_note_rounded,
                  color: colorScheme.primary,
                ),
                title: const Text('Admin Catalog Editor'),
                subtitle: const Text('Add, edit, or toggle stock on live tiles'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(AppConstants.adminCatalogRoute),
              ),
            ),
            const SizedBox(height: AppConstants.gutterLg),
          ],
          TerraCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('Dark Atelier Appearance'),
                  subtitle: Text(
                    isDark
                        ? 'Deep Espresso & Almond active'
                        : 'Warm Stone & Umber active',
                  ),
                  value: isDark,
                  onChanged: (enabled) {
                    ref
                        .read(themeModeProvider.notifier)
                        .setThemeMode(enabled ? ThemeMode.dark : ThemeMode.light);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.verified_outlined),
                  title: const Text('Foundation Diagnostics'),
                  subtitle: const Text('App version, environment & platform info'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppConstants.statusRoute),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
