import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../domain/auth_validators.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/usecases/sign_up.dart';
import '../cubit/auth_cubit.dart';
import '../widgets/auth_scaffold.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  UserRole _role = UserRole.buyer;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthCubit>().signUp(
      SignUpParams(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        role: _role,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'Buy with confidence or sell without the lowball calls.',
      child: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          final loading = state is AuthLoading;
          return Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('I want to', style: theme.textTheme.titleSmall),
                AppSpacing.gapSm,
                SegmentedButton<UserRole>(
                  key: const Key('signup-role'),
                  segments: [
                    for (final role in UserRole.selfService)
                      ButtonSegment(
                        value: role,
                        label: Text(role == UserRole.buyer ? 'Buy' : 'Sell'),
                        icon: Icon(
                          role == UserRole.buyer
                              ? Icons.search_rounded
                              : Icons.sell_outlined,
                        ),
                      ),
                  ],
                  selected: {_role},
                  onSelectionChanged: loading
                      ? null
                      : (selection) => setState(() => _role = selection.first),
                ),
                AppSpacing.gapXs,
                Text(_role.description, style: theme.textTheme.bodySmall),
                AppSpacing.gapXl,
                TextFormField(
                  key: const Key('signup-name'),
                  controller: _name,
                  enabled: !loading,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: AuthValidators.name,
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('signup-email'),
                  controller: _email,
                  enabled: !loading,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator: AuthValidators.email,
                  onChanged: (_) => context.read<AuthCubit>().clearError(),
                ),
                AppSpacing.gapLg,
                TextFormField(
                  key: const Key('signup-password'),
                  controller: _password,
                  enabled: !loading,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    helperText:
                        'At least ${AuthValidators.minPasswordLength} characters',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Show password' : 'Hide password',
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
                if (state is AuthError) ...[
                  AppSpacing.gapLg,
                  ErrorBanner(message: state.message),
                ],
                AppSpacing.gapXl,
                SubmitButton(
                  key: const Key('signup-submit'),
                  label: 'Create account',
                  loading: loading,
                  onPressed: _submit,
                ),
                AppSpacing.gapMd,
                TextButton(
                  onPressed: loading
                      ? null
                      : () {
                          context.read<AuthCubit>().clearError();
                          context.go(AppRoutes.login);
                        },
                  child: const Text('Already have an account? Log in'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
