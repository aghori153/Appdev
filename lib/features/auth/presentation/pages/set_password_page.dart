import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../domain/auth_validators.dart';
import '../../domain/usecases/change_password.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/change_password_cubit.dart';
import '../widgets/auth_scaffold.dart';

/// A new inspector's first screen: replace the generated password. The
/// router keeps them here until it's done.
class SetPasswordPage extends StatelessWidget {
  const SetPasswordPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => sl<ChangePasswordCubit>(),
    child: const _SetPasswordForm(),
  );
}

class _SetPasswordForm extends StatefulWidget {
  const _SetPasswordForm();

  @override
  State<_SetPasswordForm> createState() => _SetPasswordFormState();
}

class _SetPasswordFormState extends State<_SetPasswordForm> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    context.read<ChangePasswordCubit>().save(
      current: _current.text,
      next: _next.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChangePasswordCubit>().state;
    return AuthScaffold(
      title: 'Choose your password',
      subtitle:
          'Your manager gave you a temporary one. Replace it so only you '
          'know it.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('password-current'),
              controller: _current,
              enabled: !state.saving,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Temporary password',
                prefixIcon: const Icon(Icons.key_outlined),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: AuthValidators.password,
            ),
            AppSpacing.gapLg,
            TextFormField(
              key: const Key('password-next'),
              controller: _next,
              enabled: !state.saving,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'New password',
                helperText: 'At least ${ChangePassword.minLength} characters',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
              validator: (v) => ChangePassword.validate(v, _current.text),
            ),
            AppSpacing.gapLg,
            TextFormField(
              key: const Key('password-again'),
              controller: _again,
              enabled: !state.saving,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'New password again',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
              validator: (v) =>
                  v == _next.text ? null : "The two passwords don't match",
            ),
            if (state.error != null) ...[
              AppSpacing.gapLg,
              ErrorBanner(message: state.error!),
            ],
            AppSpacing.gapXl,
            SubmitButton(
              key: const Key('password-submit'),
              label: 'Save and start',
              loading: state.saving,
              onPressed: _submit,
            ),
            AppSpacing.gapMd,
            TextButton(
              onPressed: state.saving
                  ? null
                  : () => context.read<AuthCubit>().signOut(),
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}
