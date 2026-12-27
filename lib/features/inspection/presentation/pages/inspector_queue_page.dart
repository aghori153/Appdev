import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../auth/presentation/widgets/account_button.dart';
import '../../../listings/data/datasources/listings_remote_data_source.dart';
import '../../../listings/data/demo_listings.dart';

/// Inspector's home: pending inspection requests to pick up.
/// Starts with the empty state; the inspection feature fills it in.
class InspectorQueuePage extends StatelessWidget {
  const InspectorQueuePage({super.key});

  /// Debug builds only: publishes the six bundled demo cars, so search and
  /// detail can be tried before real inspections exist. Inspectors are the
  /// role allowed to publish listings, so the button lives here.
  Future<void> _loadDemoListings(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final remote = sl<ListingsRemoteDataSource>();
      for (final listing in DemoListings.all) {
        await remote.put(listing);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('${DemoListings.all.length} demo listings published'),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not publish demo listings: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inspection queue'),
        actions: [
          if (kDebugMode)
            IconButton(
              key: const Key('load-demo-listings'),
              tooltip: 'Load demo listings',
              icon: const Icon(Icons.auto_awesome_motion_outlined),
              onPressed: () => _loadDemoListings(context),
            ),
          const AccountButton(),
        ],
      ),
      body: const EmptyView(
        icon: Icons.assignment_outlined,
        title: 'No pending requests',
        message: 'New inspection requests from members will appear here.',
      ),
    );
  }
}
