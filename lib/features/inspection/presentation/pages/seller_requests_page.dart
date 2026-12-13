import 'package:flutter/material.dart';

import '../../../../core/widgets/empty_view.dart';
import '../../../auth/presentation/widgets/account_button.dart';

/// Seller's home: their inspection requests and the offers on each car.
/// Starts with the empty state; the inspection feature fills it in.
class SellerRequestsPage extends StatelessWidget {
  const SellerRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My cars'),
        actions: const [AccountButton()],
      ),
      body: const EmptyView(
        icon: Icons.fact_check_outlined,
        title: 'No inspection requests yet',
        message:
            'Request an inspection and our inspector will photograph '
            'your car and publish it for buyers.',
      ),
    );
  }
}
