import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/car_validators.dart';
import '../../domain/entities/inspection_request.dart';
import '../cubit/request_actions_cubits.dart';

/// The member describes their car and asks for an inspection.
class RequestInspectionPage extends StatelessWidget {
  const RequestInspectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<RequestInspectionCubit>(),
      child: const _RequestForm(),
    );
  }
}

class _RequestForm extends StatefulWidget {
  const _RequestForm();

  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  static const cities = [
    'Karachi',
    'Lahore',
    'Islamabad',
    'Rawalpindi',
    'Faisalabad',
    'Multan',
    'Peshawar',
    'Hyderabad',
  ];
  static const fuels = ['Petrol', 'Diesel', 'Hybrid', 'Electric', 'CNG'];

  final _formKey = GlobalKey<FormState>();
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _mileage = TextEditingController();
  final _price = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  String? _city;
  String _transmission = 'Automatic';
  String _fuel = 'Petrol';

  @override
  void dispose() {
    for (final c in [
      _make,
      _model,
      _year,
      _mileage,
      _price,
      _address,
      _phone,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthCubit>().state;
    if (auth is! Authenticated) return;
    context.read<RequestInspectionCubit>().submit(
      seller: auth.user,
      car: CarDetails(
        make: _make.text.trim(),
        model: _model.text.trim(),
        year: int.parse(_year.text.trim()),
        mileageKm: CarValidators.parseNumber(_mileage.text)!,
        city: _city!,
        askingPrice: CarValidators.parseNumber(_price.text)!,
        transmission: _transmission,
        fuel: _fuel,
        address: _address.text.trim(),
        phone: _phone.text.trim(),
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[\d,]'))];
    return BlocConsumer<RequestInspectionCubit, RequestFormState>(
      listener: (context, state) {
        if (state is RequestFormSent) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Request sent. An inspector will call you.'),
            ),
          );
          Navigator.of(context).pop();
        }
      },
      builder: (context, state) {
        final sending = state is RequestFormSending;
        return Scaffold(
          appBar: AppBar(title: const Text('Request inspection')),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: AppSpacing.screen,
              children: [
                if (state is RequestFormFailure) ...[
                  ErrorBanner(message: state.message),
                  AppSpacing.gapMd,
                ],
                Text('Your car', style: theme.textTheme.titleMedium),
                AppSpacing.gapMd,
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('field-make'),
                        controller: _make,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Make',
                          hintText: 'Honda',
                        ),
                        validator: (v) => CarValidators.required(v, 'make'),
                      ),
                    ),
                    AppSpacing.gapMd,
                    Expanded(
                      child: TextFormField(
                        key: const Key('field-model'),
                        controller: _model,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Model',
                          hintText: 'Civic',
                        ),
                        validator: (v) => CarValidators.required(v, 'model'),
                      ),
                    ),
                  ],
                ),
                AppSpacing.gapMd,
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('field-year'),
                        controller: _year,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        decoration: const InputDecoration(labelText: 'Year'),
                        validator: CarValidators.year,
                      ),
                    ),
                    AppSpacing.gapMd,
                    Expanded(
                      child: TextFormField(
                        key: const Key('field-mileage'),
                        controller: _mileage,
                        keyboardType: TextInputType.number,
                        inputFormatters: digits,
                        decoration: const InputDecoration(
                          labelText: 'Mileage',
                          suffixText: 'km',
                        ),
                        validator: CarValidators.mileage,
                      ),
                    ),
                  ],
                ),
                AppSpacing.gapMd,
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'Automatic', label: Text('Automatic')),
                    ButtonSegment(value: 'Manual', label: Text('Manual')),
                  ],
                  selected: {_transmission},
                  onSelectionChanged: (s) =>
                      setState(() => _transmission = s.first),
                ),
                AppSpacing.gapMd,
                DropdownButtonFormField<String>(
                  key: const Key('field-fuel'),
                  initialValue: _fuel,
                  decoration: const InputDecoration(labelText: 'Fuel'),
                  items: [
                    for (final f in fuels)
                      DropdownMenuItem(value: f, child: Text(f)),
                  ],
                  onChanged: (v) => setState(() => _fuel = v ?? _fuel),
                ),
                AppSpacing.gapMd,
                TextFormField(
                  key: const Key('field-price'),
                  controller: _price,
                  keyboardType: TextInputType.number,
                  inputFormatters: digits,
                  decoration: const InputDecoration(
                    labelText: 'Asking price',
                    prefixText: 'Rs ',
                  ),
                  validator: CarValidators.price,
                ),
                AppSpacing.gapXl,
                Text('Where to inspect it', style: theme.textTheme.titleMedium),
                AppSpacing.gapMd,
                DropdownButtonFormField<String>(
                  key: const Key('field-city'),
                  initialValue: _city,
                  decoration: const InputDecoration(labelText: 'City'),
                  items: [
                    for (final c in cities)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _city = v),
                  validator: (v) => v == null ? 'Choose a city' : null,
                ),
                AppSpacing.gapMd,
                TextFormField(
                  key: const Key('field-address'),
                  controller: _address,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    hintText: 'House, street, area',
                  ),
                  validator: (v) => CarValidators.required(v, 'address'),
                ),
                AppSpacing.gapMd,
                TextFormField(
                  key: const Key('field-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    hintText: '0300 1234567',
                  ),
                  validator: CarValidators.phone,
                ),
                AppSpacing.gapMd,
                TextFormField(
                  key: const Key('field-notes'),
                  controller: _notes,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Notes for the inspector (optional)',
                    hintText: 'Known issues, best time to visit...',
                  ),
                ),
                AppSpacing.gapXl,
                FilledButton(
                  key: const Key('submit-request'),
                  onPressed: sending ? null : _submit,
                  child: sending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Send request'),
                ),
                AppSpacing.gapLg,
              ],
            ),
          ),
        );
      },
    );
  }
}
