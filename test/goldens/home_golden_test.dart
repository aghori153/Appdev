import 'package:alchemist/alchemist.dart';
import 'package:bidcar/app/home/home_page.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../helpers/mock_cubits.dart';
import '../helpers/mocks.dart';

/// The member home at phone size: search hero on 61.8% of the height,
/// selling on the remaining 38.2%.
Widget _home(ThemeData theme) {
  return BlocProvider<AuthCubit>.value(
    value: mockAuthCubit(const Authenticated(TestUsers.member)),
    // A full screen with an AppBar needs MaterialApp above it (for its
    // localised labels), so each scenario gets a small app of its own.
    child: SizedBox(
      width: 390,
      height: 844,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: const HomePage(),
      ),
    ),
  );
}

void main() {
  goldenTest(
    'home screen',
    fileName: 'home',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(name: 'light', child: _home(AppTheme.light)),
        GoldenTestScenario(name: 'dark', child: _home(AppTheme.dark)),
      ],
    ),
  );
}
