import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/navigation_back.dart';
import '../../../shared/widgets/terra_components.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';

/// Admin-only console to provision and manage Salesman & Company Team logins.
class AdminTeamScreen extends ConsumerStatefulWidget {
  const AdminTeamScreen({super.key});

  @override
  ConsumerState<AdminTeamScreen> createState() => _AdminTeamScreenState();
}

class _AdminTeamScreenState extends ConsumerState<AdminTeamScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateAccountSheet(BuildContext context) async {
    final result = await showModalBottomSheet<_ProvisionResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _CreateTeamAccountSheet(),
    );
    if (result == null || !context.mounted) return;

    final credsText =
        '${AppConfig.appName} Login Credentials\n'
        'Name: ${result.user.name}\n'
        'Role: ${result.user.role.label}\n'
        'Email: ${result.user.email}\n'
        'Temporary Password: ${result.temporaryPassword}\n'
        'Please sign in and update your password in the Account tab.';

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Account Created'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Share these login credentials securely with ${result.user.name}:',
              style: Theme.of(dlgCtx).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppConstants.gutterMd),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppConstants.gutterMd),
              decoration: BoxDecoration(
                color: Theme.of(dlgCtx).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppConstants.radiusDefault),
                border: Border.all(
                  color: Theme.of(dlgCtx).colorScheme.outlineVariant,
                ),
              ),
              child: SelectableText(
                credsText,
                style: TerraTypography.tabular(
                  Theme.of(dlgCtx).textTheme.bodySmall,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Done'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: credsText));
              if (dlgCtx.mounted) {
                Navigator.of(dlgCtx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Login credentials copied to clipboard'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy Details'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleActive(BuildContext context, AppUser member) async {
    final nextActive = !member.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          nextActive ? 'Reactivate Account?' : 'Deactivate Account?',
        ),
        content: Text(
          nextActive
              ? 'Restore ${member.name} (${member.email}) access to ${AppConfig.appName}?'
              : 'Immediately revoke ${member.name} (${member.email}) from signing in or reading company data?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(nextActive ? 'Reactivate' : 'Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(authControllerProvider.notifier).setTeamAccountActive(
            uid: member.id,
            isActive: nextActive,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextActive
                  ? '${member.name} reactivated'
                  : '${member.name} deactivated',
            ),
          ),
        );
      }
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _sendResetEmail(BuildContext context, AppUser member) async {
    try {
      await ref
          .read(authControllerProvider.notifier)
          .sendPasswordReset(member.email);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Password reset email sent to ${member.email}'),
          ),
        );
      }
    } on AppException catch (e) {
      if (context.mounted) {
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
    final currentUser = ref.watch(authControllerProvider);

    if (!(currentUser?.isAdmin ?? false)) {
      return TerraBackScope(
        fallbackRoute: AppConstants.accountRoute,
        child: Scaffold(
          appBar: AppBar(
            leading: const TerraBackButton(
              fallbackRoute: AppConstants.accountRoute,
            ),
            title: const Text('Team Accounts'),
          ),
          body: const ErrorView(
            title: 'Admin Access Required',
            message:
                'Only authorized JK Trading Co. Admins can view or create salesman and team logins.',
          ),
        ),
      );
    }

    final teamAsync = ref.watch(teamAccountsProvider);

    return TerraBackScope(
      fallbackRoute: AppConstants.accountRoute,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 68,
          leading: const TerraBackButton(
            fallbackRoute: AppConstants.accountRoute,
          ),
          title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Team & Salesman Logins',
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: TerraTypography.displayFont,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Admin-only account provisioning',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppConstants.gutterSm),
            child: FilledButton.icon(
              onPressed: () => _openCreateAccountSheet(context),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Create'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContainer(
          child: teamAsync.when(
            data: (members) {
              final q = _searchQuery.toLowerCase();
              final filtered = members.where((m) {
                if (q.isEmpty) return true;
                return m.name.toLowerCase().contains(q) ||
                    m.email.toLowerCase().contains(q) ||
                    (m.salesmanCode?.toLowerCase().contains(q) ?? false) ||
                    (m.territory?.toLowerCase().contains(q) ?? false);
              }).toList(growable: false);
              final activeCount = members.where((m) => m.isActive).length;

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TerraCard(
                          tone: TerraCardTone.container,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ACCESS CONTROL',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.primary,
                                        letterSpacing: 0.9,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Only accounts you create here can open the app.',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppConstants.gutterSm),
                              TerraStatusPill(
                                label: '$activeCount / ${members.length} Active',
                                tone: TerraPillTone.success,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppConstants.gutterMd),
                        TextField(
                          controller: _searchController,
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.trim()),
                          decoration: InputDecoration(
                            hintText: 'Search team member, email, code...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                    icon: const Icon(Icons.close_rounded),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: AppConstants.gutterMd),
                      ],
                    ),
                  ),
                  if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: TerraCard(
                        tone: TerraCardTone.container,
                        child: Column(
                          children: [
                            Icon(
                              Icons.manage_accounts_outlined,
                              size: 40,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: AppConstants.gutterSm),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? 'No matching team account'
                                  : 'No salesman or team accounts yet',
                              style: theme.textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppConstants.gutterXs),
                            Text(
                              'Tap Create above to issue a login for a salesman or team member.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: AppConstants.gutterMd),
                      itemBuilder: (context, index) {
                        final member = filtered[index];
                        return _TeamMemberCard(
                          member: member,
                          isSelf: member.id == currentUser?.id,
                          onToggleActive: () => _toggleActive(context, member),
                          onResetPassword: () =>
                              _sendResetEmail(context, member),
                        );
                      },
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ErrorView(
              title: 'Could Not Load Team Accounts',
              message: e.toString(),
              retryLabel: 'Retry',
              onRetry: () => ref.invalidate(teamAccountsProvider),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _TeamMemberCard extends StatelessWidget {
  const _TeamMemberCard({
    required this.member,
    required this.isSelf,
    required this.onToggleActive,
    required this.onResetPassword,
  });

  final AppUser member;
  final bool isSelf;
  final VoidCallback onToggleActive;
  final VoidCallback onResetPassword;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.terraColors;

    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontFamily: TerraTypography.displayFont,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      member.email,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              TerraStatusPill(
                label: member.isActive ? 'Active' : 'Deactivated',
                tone: member.isActive
                    ? TerraPillTone.success
                    : TerraPillTone.error,
              ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterSm),
          Wrap(
            spacing: AppConstants.gutterXs,
            runSpacing: AppConstants.gutterXs,
            children: [
              TerraStatusPill(
                label: member.role.label,
                tone: member.role == UserRole.team
                    ? TerraPillTone.tertiary
                    : TerraPillTone.neutral,
              ),
              if (member.salesmanCode != null &&
                  member.salesmanCode!.isNotEmpty)
                TerraMonoBadge(text: member.salesmanCode!),
              if (member.mustChangePassword)
                const TerraStatusPill(
                  label: 'Temp Password',
                  tone: TerraPillTone.warning,
                ),
              if (member.territory != null && member.territory!.isNotEmpty)
                Text(
                  member.territory!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.gutterMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onResetPassword,
                  icon: const Icon(Icons.mail_lock_outlined, size: 16),
                  label: const Text('Reset Pass'),
                ),
              ),
              const SizedBox(width: AppConstants.gutterSm),
              if (!isSelf)
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: onToggleActive,
                    icon: Icon(
                      member.isActive
                          ? Icons.person_off_outlined
                          : Icons.how_to_reg_outlined,
                      size: 16,
                      color: member.isActive
                          ? colorScheme.error
                          : semantic.success,
                    ),
                    label: Text(member.isActive ? 'Deactivate' : 'Reactivate'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProvisionResult {
  const _ProvisionResult({
    required this.user,
    required this.temporaryPassword,
  });

  final AppUser user;
  final String temporaryPassword;
}

class _CreateTeamAccountSheet extends ConsumerStatefulWidget {
  const _CreateTeamAccountSheet();

  @override
  ConsumerState<_CreateTeamAccountSheet> createState() =>
      _CreateTeamAccountSheetState();
}

class _CreateTeamAccountSheetState
    extends ConsumerState<_CreateTeamAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _branchController = TextEditingController(text: AppConfig.appName);
  final _codeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _territoryController = TextEditingController();
  final _targetController = TextEditingController();

  UserRole _role = UserRole.salesman;
  bool _linkSalesmanLedger = true;
  bool _obscure = false;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _codeController.text =
        'JK-SLM-${(DateTime.now().millisecond % 90 + 10)}';
    _generateStrongPassword();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _branchController.dispose();
    _codeController.dispose();
    _phoneController.dispose();
    _territoryController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  void _generateStrongPassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789@#';
    final rng = Random.secure();
    final pass = List.generate(
      10,
      (_) => chars[rng.nextInt(chars.length)],
    ).join();
    _passwordController.text = pass;
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final tempPass = _passwordController.text;
      final created = await ref
          .read(authControllerProvider.notifier)
          .createTeamAccount(
            name: _nameController.text.trim(),
            email: _emailController.text.trim(),
            temporaryPassword: tempPass,
            role: _role,
            companyName: _branchController.text.trim(),
            salesmanCode:
                _role == UserRole.salesman ? _codeController.text.trim() : null,
            phone: _phoneController.text.trim(),
            territory: _territoryController.text.trim(),
            monthlyTargetInr:
                double.tryParse(_targetController.text.trim()) ?? 0.0,
            linkSalesmanLedger:
                _role == UserRole.salesman && _linkSalesmanLedger,
          );
      if (mounted) {
        Navigator.of(context).pop(
          _ProvisionResult(user: created, temporaryPassword: tempPass),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.message;
          _saving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = 'Could not create team account. Please try again.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.pageMargin,
        0,
        AppConstants.pageMargin,
        AppConstants.gutterLg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Create Team Login',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontFamily: TerraTypography.displayFont,
                ),
              ),
              const SizedBox(height: AppConstants.gutterXs),
              Text(
                'Use the salesman’s email or an assigned company email. Your Admin session stays active.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
              SegmentedButton<UserRole>(
                segments: const [
                  ButtonSegment(
                    value: UserRole.salesman,
                    label: Text('Salesman'),
                    icon: Icon(Icons.badge_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: UserRole.team,
                    label: Text('Company Team'),
                    icon: Icon(Icons.business_center_outlined, size: 18),
                  ),
                ],
                selected: {_role},
                onSelectionChanged: (sel) => setState(() => _role = sel.first),
              ),
              const SizedBox(height: AppConstants.gutterMd),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  hintText: 'e.g. Kiran Deshmukh',
                ),
                validator: (val) => (val == null || val.trim().isEmpty)
                    ? 'Full name is required'
                    : null,
              ),
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email ID *',
                  hintText: 'salesman@gmail.com or name@jktiles.com',
                ),
                validator: (val) {
                  final v = val?.trim() ?? '';
                  if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Temporary Password *',
                  helperText: 'Minimum 8 characters; user can change after login',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Generate strong password',
                        onPressed: _generateStrongPassword,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                      IconButton(
                        tooltip: _obscure ? 'Show' : 'Hide',
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
                validator: (val) {
                  if ((val ?? '').length < 8) {
                    return 'Use at least 8 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.gutterSm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _branchController,
                      decoration: const InputDecoration(
                        labelText: 'Showroom / Branch',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone',
                      ),
                    ),
                  ),
                ],
              ),
              if (_role == UserRole.salesman) ...[
                const SizedBox(height: AppConstants.gutterSm),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _linkSalesmanLedger,
                  onChanged: (v) => setState(() => _linkSalesmanLedger = v),
                  title: Text(
                    'Create Salesman Live Ledger Profile',
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'Adds this salesman to the Salesmen tab automatically',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                if (_linkSalesmanLedger) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _codeController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Salesman Code',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppConstants.gutterSm),
                      Expanded(
                        child: TextFormField(
                          controller: _territoryController,
                          decoration: const InputDecoration(
                            labelText: 'Territory / Zone',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.gutterSm),
                  TextFormField(
                    controller: _targetController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Monthly Target (INR)',
                      hintText: '400000',
                    ),
                  ),
                ],
              ],
              if (_errorText != null) ...[
                const SizedBox(height: AppConstants.gutterSm),
                Text(
                  _errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppConstants.gutterLg),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator.adaptive(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.verified_user_outlined),
                label: Text(_saving ? 'Creating Account...' : 'Create Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
