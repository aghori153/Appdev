import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../auth/domain/auth_validators.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/widgets/auth_scaffold.dart';
import '../../domain/entities/new_inspector.dart';
import '../cubit/management_cubits.dart';

/// Name and email in, a login to hand over out.
Future<void> showAddInspectorSheet(BuildContext context) {
  final auth = context.read<AuthCubit>().state;
  if (auth is! Authenticated) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // A stray tap outside must not close it: the password shows only once.
    isDismissible: false,
    enableDrag: false,
    showDragHandle: false,
    builder: (_) => BlocProvider(
      create: (_) => sl<CreateInspectorCubit>(),
      child: AddInspectorSheet(managerId: auth.user.uid),
    ),
  );
}

class AddInspectorSheet extends StatefulWidget {
  const AddInspectorSheet({super.key, required this.managerId});

  final String managerId;

  @override
  State<AddInspectorSheet> createState() => _AddInspectorSheetState();
}

class _AddInspectorSheetState extends State<AddInspectorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<CreateInspectorCubit>().create(
      managerId: widget.managerId,
      name: _name.text,
      email: _email.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CreateInspectorCubit>().state;
    final created = state.created;
    return PopScope(
      // The back button works on the form, but not while saving or while
      // the password is showing: "Done" closes that.
      canPop: !state.saving && created == null,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: created == null ? _form(context, state) : _Login(created),
        ),
      ),
    );
  }

  Widget _form(BuildContext context, CreateInspectorState state) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add an inspector', style: theme.textTheme.titleLarge),
          AppSpacing.gapXs,
          Text(
            'BidCar makes a temporary password for you to pass on.',
            style: theme.textTheme.bodyMedium,
          ),
          AppSpacing.gapLg,
          TextFormField(
            key: const Key('inspector-name'),
            controller: _name,
            enabled: !state.saving,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Full name'),
            validator: AuthValidators.name,
          ),
          AppSpacing.gapMd,
          TextFormField(
            key: const Key('inspector-email'),
            controller: _email,
            enabled: !state.saving,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: const InputDecoration(labelText: 'Email'),
            validator: AuthValidators.email,
          ),
          if (state.error != null) ...[
            AppSpacing.gapMd,
            ErrorBanner(message: state.error!),
          ],
          AppSpacing.gapLg,
          SubmitButton(
            key: const Key('inspector-create'),
            label: 'Create account',
            loading: state.saving,
            onPressed: _submit,
          ),
          AppSpacing.gapSm,
          TextButton(
            onPressed: state.saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

/// The new login, shown once.
class _Login extends StatefulWidget {
  const _Login(this.login);

  final NewInspector login;

  @override
  State<_Login> createState() => _LoginState();
}

class _LoginState extends State<_Login> {
  /// Shown on the button itself: a snack bar would sit behind the sheet.
  bool _copied = false;

  NewInspector get login => widget.login;

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(
        text:
            'BidCar inspector login\n'
            'Email: ${login.email}\n'
            'Temporary password: ${login.password}',
      ),
    );
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "${login.name}'s account is ready",
          style: theme.textTheme.titleLarge,
        ),
        AppSpacing.gapSm,
        Text(
          "Pass this login on now. The password won't be shown again, and "
          "they'll choose their own when they first log in.",
          style: theme.textTheme.bodyMedium,
        ),
        AppSpacing.gapLg,
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
            borderRadius: AppRadius.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Email', style: theme.textTheme.labelSmall),
              SelectableText(login.email, style: theme.textTheme.bodyLarge),
              AppSpacing.gapMd,
              Text('Temporary password', style: theme.textTheme.labelSmall),
              SelectableText(
                login.password,
                key: const Key('new-password'),
                style: theme.textTheme.titleLarge?.copyWith(letterSpacing: 1.5),
              ),
            ],
          ),
        ),
        AppSpacing.gapLg,
        FilledButton.icon(
          key: const Key('copy-login'),
          onPressed: _copy,
          icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded),
          label: Text(_copied ? 'Copied' : 'Copy login'),
        ),
        AppSpacing.gapSm,
        TextButton(
          key: const Key('login-done'),
          onPressed: () => Navigator.pop(context),
          child: const Text("Done, I've passed it on"),
        ),
      ],
    );
  }
}
