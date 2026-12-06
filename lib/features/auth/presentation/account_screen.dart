import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/widgets/adaptive_scaffold.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';

/// Customer & Dealer account screen with Firebase readiness banner & theme toggle.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _companyController = TextEditingController();
  bool _isRegister = false;
  UserRole _selectedRole = UserRole.customer;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _companyController.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid email and at least 4 characters.'),
        ),
      );
      return;
    }

    final notifier = ref.read(authControllerProvider.notifier);
    if (_isRegister) {
      await notifier.register(
        name: _nameController.text.trim().isEmpty
            ? email.split('@').first
            : _nameController.text.trim(),
        email: email,
        password: password,
        role: _selectedRole,
        companyName: _companyController.text,
      );
    } else {
      await notifier.signIn(
        email: email,
        password: password,
        role: _selectedRole,
        companyName: _companyController.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider);
    final isDark = theme.brightness == Brightness.dark;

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
          Card(
            child: ListTile(
              leading: Icon(
                Icons.cloud_off_rounded,
                color: theme.colorScheme.primary,
              ),
              title: const Text('Cloud Sync: Preview Mode'),
              subtitle: const Text(
                'Running with local catalog & session auth. Connect Firebase in Phase 2B for live cloud accounts & catalog.',
              ),
            ),
          ),
          const SizedBox(height: AppConstants.spaceMd),
          if (user != null) ...[
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.primary),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spaceLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          child: Icon(
                            user.isDealer
                                ? Icons.storefront_rounded
                                : Icons.person_rounded,
                          ),
                        ),
                        const SizedBox(width: AppConstants.spaceMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                user.email,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Wrap(
                      spacing: AppConstants.spaceSm,
                      runSpacing: AppConstants.spaceSm,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.verified_user_outlined, size: 16),
                          label: Text(user.role.label),
                        ),
                        if (user.companyName != null &&
                            user.companyName!.isNotEmpty)
                          Chip(label: Text(user.companyName!)),
                      ],
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Text(
                      user.isDealer
                          ? 'Dealer trade pricing is active across the Catalog, Calculator, and Inquiry screens.'
                          : 'Customer MRP pricing is active. Switch to Dealer mode below to preview trade rates.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Row(
                      children: [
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
                        const SizedBox(width: AppConstants.spaceSm),
                        FilledButton(
                          onPressed: () => ref
                              .read(authControllerProvider.notifier)
                              .signOut(),
                          child: const Text('Sign Out'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.spaceLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Sign In')),
                        ButtonSegment(value: true, label: Text('Register')),
                      ],
                      selected: {_isRegister},
                      onSelectionChanged: (sel) =>
                          setState(() => _isRegister = sel.first),
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    Text(
                      'Account Type',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    SegmentedButton<UserRole>(
                      segments: [
                        for (final role in UserRole.values)
                          ButtonSegment(value: role, label: Text(role.label)),
                      ],
                      selected: {_selectedRole},
                      onSelectionChanged: (sel) =>
                          setState(() => _selectedRole = sel.first),
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    if (_isRegister) ...[
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                        ),
                      ),
                      const SizedBox(height: AppConstants.spaceSm),
                    ],
                    if (_selectedRole == UserRole.dealer) ...[
                      TextField(
                        controller: _companyController,
                        decoration: const InputDecoration(
                          labelText: 'Firm / Showroom Name',
                        ),
                      ),
                      const SizedBox(height: AppConstants.spaceSm),
                    ],
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: AppConstants.spaceMd),
                    FilledButton(
                      onPressed: _submitAuth,
                      child: Text(
                        _isRegister ? 'Create Preview Account' : 'Sign In',
                      ),
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    const Divider(),
                    const SizedBox(height: AppConstants.spaceSm),
                    Text(
                      'Quick Role Preview',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppConstants.spaceSm),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .enterPreviewRole(UserRole.customer),
                            child: const Text('Guest Customer'),
                          ),
                        ),
                        const SizedBox(width: AppConstants.spaceSm),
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
                ),
              ),
            ),
          ],
          const SizedBox(height: AppConstants.spaceMd),
          Card(
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('Luxury Dark Appearance'),
                  subtitle: Text(
                    isDark
                        ? 'Deep Charcoal & Warm Gold active'
                        : 'Warm Ivory & Bronze active',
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
