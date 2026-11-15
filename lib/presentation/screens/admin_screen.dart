import 'package:flutter/material.dart';

import 'rooms_screen.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: Theme.of(context).colorScheme.secondaryContainer,
          padding: const EdgeInsets.all(10),
          child: const Text(
            'Admin view: every booking from every student. Tap a red slot to force-cancel it.',
            textAlign: TextAlign.center,
          ),
        ),
        const Expanded(child: RoomsScreen(adminMode: true)),
      ],
    );
  }
}
