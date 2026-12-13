import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_view.dart';
import '../../../auth/presentation/widgets/account_button.dart';

/// Inspector's home: pending inspection requests to pick up.
/// Starts with the empty state; the inspection feature fills it in.
class InspectorQueuePage extends StatelessWidget {
  const InspectorQueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inspection queue'),
        actions: const [AccountButton()],
      ),
      body: const EmptyView(
        icon: Icons.assignment_outlined,
        title: 'No pending requests',
        message: 'New inspection requests from sellers will appear here.',
      ),
    );
  }
}
