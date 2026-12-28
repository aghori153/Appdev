import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/inspection/presentation/widgets/angle_ring.dart';
import 'package:bidcar/features/inspection/presentation/widgets/request_card.dart';
import 'package:flutter/material.dart';

import '../helpers/inspection_fakes.dart';

/// The ring on the dark camera background it's drawn on.
Widget _ring(int taken, int total) {
  return Theme(
    data: AppTheme.dark,
    child: Container(
      width: 120,
      height: 120,
      color: Colors.black,
      alignment: Alignment.center,
      child: AngleRing(taken: taken, total: total),
    ),
  );
}

Widget _card(ThemeData theme, InspectionRequest request, {Widget? action}) {
  return SizedBox(
    width: 360,
    height: 240,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.topCenter,
            child: RequestCard(
              request: request,
              details: const ['Ali Khan · 0300 1234567'],
              action: action,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  goldenTest(
    'angle ring',
    fileName: 'angle_ring',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        GoldenTestScenario(name: 'start', child: _ring(0, 36)),
        GoldenTestScenario(name: 'a third round', child: _ring(12, 36)),
        GoldenTestScenario(name: 'interior', child: _ring(7, 12)),
        GoldenTestScenario(name: 'done', child: _ring(36, 36)),
      ],
    ),
  );

  goldenTest(
    'request card',
    fileName: 'request_card',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(
          name: 'pending, with action',
          child: _card(
            AppTheme.light,
            testRequest(),
            action: FilledButton.tonal(
              style: AppTheme.compactButton,
              onPressed: () {},
              child: const Text('Start inspection'),
            ),
          ),
        ),
        GoldenTestScenario(
          name: 'being inspected',
          child: _card(
            AppTheme.light,
            testRequest(status: InspectionStatus.inProgress),
          ),
        ),
        GoldenTestScenario(
          name: 'live, dark',
          child: _card(
            AppTheme.dark,
            testRequest(status: InspectionStatus.published),
          ),
        ),
      ],
    ),
  );
}
