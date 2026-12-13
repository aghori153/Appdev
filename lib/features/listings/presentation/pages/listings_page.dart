import 'package:flutter/material.dart';

import '../../../../core/widgets/bidcar_logo.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../auth/presentation/widgets/account_button.dart';

/// Buyer's home screen: the live list of inspected cars. For now it shows the
/// empty state; the listings feature fills it with real data.
class ListingsPage extends StatelessWidget {
  const ListingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BidCarLogo(size: 22),
        actions: const [AccountButton()],
      ),
      body: const EmptyView(
        icon: Icons.directions_car_outlined,
        title: 'No cars listed yet',
        message:
            'Inspected cars will appear here as soon as they are '
            'published.',
      ),
    );
  }
}
