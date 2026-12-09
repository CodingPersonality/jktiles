import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/salesman_models.dart';
import '../salesmen_providers.dart';

/// Opens a bottom sheet to create or edit a [SalesmanProfile].
Future<bool> showSalesmanFormSheet({
  required BuildContext context,
  SalesmanProfile? initial,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _SalesmanFormSheet(initial: initial),
  );
  return saved ?? false;
}

class _SalesmanFormSheet extends ConsumerStatefulWidget {
  const _SalesmanFormSheet({this.initial});

  final SalesmanProfile? initial;

  @override
  ConsumerState<_SalesmanFormSheet> createState() => _SalesmanFormSheetState();
}

class _SalesmanFormSheetState extends ConsumerState<_SalesmanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _companyController;
  late final TextEditingController _phoneController;
  late final TextEditingController _territoryController;
  late final TextEditingController _emailController;
  late final TextEditingController _targetController;

  late SalesmanRoleType _roleType;
  late bool _isActive;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    _nameController = TextEditingController(text: p?.name ?? '');
    _codeController = TextEditingController(
      text: p?.code ?? 'JK-SLM-${DateTime.now().millisecond.toString().padLeft(3, '0')}',
    );
    _companyController = TextEditingController(
      text: p?.companyName ?? 'JK Tiles Co.',
    );
    _phoneController = TextEditingController(text: p?.phone ?? '');
    _territoryController = TextEditingController(text: p?.territory ?? '');
    _emailController = TextEditingController(text: p?.email ?? '');
    _targetController = TextEditingController(
      text: p != null && p.monthlyTargetInr > 0
          ? p.monthlyTargetInr.toStringAsFixed(0)
          : '',
    );
    _roleType = p?.roleType ?? SalesmanRoleType.salesman;
    _isActive = p?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _territoryController.dispose();
    _emailController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final target = double.tryParse(_targetController.text.trim()) ?? 0.0;
      final profile = SalesmanProfile(
        id: widget.initial?.id ?? '',
        name: _nameController.text.trim(),
        code: _codeController.text.trim().toUpperCase(),
        roleType: _roleType,
        companyName: _companyController.text.trim(),
        phone: _phoneController.text.trim(),
        territory: _territoryController.text.trim(),
        email: _emailController.text.trim(),
        monthlyTargetInr: target < 0 ? 0.0 : target,
        isActive: _isActive,
        updatedAt: DateTime.now(),
      );
      await ref.read(salesmenRepositoryProvider).saveSalesman(profile);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString();
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEditing = widget.initial != null;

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
                isEditing
                    ? 'Edit Salesman / Distributor'
                    : 'Add Salesman / Distributor',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontFamily: TerraTypography.displayFont,
                ),
              ),
              const SizedBox(height: AppConstants.gutterXs),
              Text(
                'Visible to the whole team for live ledger tracking.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppConstants.gutterMd),
              SegmentedButton<SalesmanRoleType>(
                segments: const [
                  ButtonSegment(
                    value: SalesmanRoleType.salesman,
                    label: Text('Salesman'),
                    icon: Icon(Icons.badge_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: SalesmanRoleType.distributor,
                    label: Text('Distributor'),
                    icon: Icon(Icons.storefront_outlined, size: 18),
                  ),
                ],
                selected: {_roleType},
                onSelectionChanged: (selection) {
                  setState(() => _roleType = selection.first);
                },
              ),
              const SizedBox(height: AppConstants.gutterMd),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full Name / Firm Name *',
                  hintText: 'e.g. Arjun Rao or Kavitha Ceramics',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.gutterSm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Partner Code *',
                        hintText: 'JK-SLM-01',
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Code required';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone',
                        hintText: '9845011223',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _companyController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Showroom / Company',
                  hintText: 'JK Tiles Co. · Branch or Agency',
                ),
              ),
              const SizedBox(height: AppConstants.gutterSm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _territoryController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Territory / Zone',
                        hintText: 'East Bengaluru',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppConstants.gutterSm),
                  Expanded(
                    child: TextFormField(
                      controller: _targetController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Monthly Target (INR)',
                        hintText: '450000',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.gutterSm),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (Optional)',
                  hintText: 'name@company.com',
                ),
              ),
              const SizedBox(height: AppConstants.gutterXs),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
                title: Text('Active Partner', style: theme.textTheme.titleSmall),
                subtitle: Text(
                  _isActive
                      ? 'Included in live field sales roster'
                      : 'Marked inactive / archived',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: AppConstants.gutterXs),
                Text(
                  _errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppConstants.gutterMd),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(isEditing ? Icons.save_rounded : Icons.add_rounded),
                label: Text(
                  _saving
                      ? 'Saving...'
                      : (isEditing ? 'Save Changes' : 'Add to Live Directory'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
