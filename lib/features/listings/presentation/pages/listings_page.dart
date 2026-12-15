import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/widgets/empty_view.dart';

/// Search results: inspected cars matching [query]. For now it shows the
/// empty state; the listings feature fills it with live data.
class ListingsPage extends StatelessWidget {
  const ListingsPage({super.key, this.query});

  /// What the member typed or picked on the home screen. Null shows all cars.
  final String? query;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(query == null ? 'All cars' : 'Results for "$query"'),
      ),
      body: EmptyView(
        icon: Icons.directions_car_outlined,
        title: 'No cars listed yet',
        message:
            'Inspected cars will appear here as soon as they are '
            'published.',
        actionLabel: 'Preview a 360° car',
        onAction: () => context.push(AppRoutes.spinPreview),
      ),
    );
  }
}
