import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_view.dart';

/// "Post a listing" leads here: the member's own cars, from inspection
/// request to published listing with offers. The inspection feature adds
/// the request form and the list.
class MyListingsPage extends StatelessWidget {
  const MyListingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My listings')),
      body: const EmptyView(
        icon: Icons.fact_check_outlined,
        title: 'No listings yet',
        message:
            'Request an inspection and our inspector will photograph '
            'your car in 360° and publish it for buyers.',
      ),
    );
  }
}
