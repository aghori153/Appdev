import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_text.dart';
import '../providers/auth_providers.dart';
import '../providers/booking_providers.dart';
import 'admin_screen.dart';
import 'my_bookings_screen.dart';
import 'rooms_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  static const _successText = {
    BookingAction.booked: 'Booked! See it under My bookings.',
    BookingAction.cancelled: 'Booking cancelled. The slot is free again.',
    BookingAction.checkedIn: 'Checked in. Enjoy the room.',
  };

  @override
  Widget build(BuildContext context) {
    ref.listen(bookingControllerProvider, (prev, next) {
      final messenger = ScaffoldMessenger.of(context);
      if (next is AsyncError) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(errorText(next.error!)),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
      } else if (prev is AsyncLoading &&
          next is AsyncData &&
          next.value != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(_successText[next.value]!)));
      }
    });

    final userAsync = ref.watch(currentUserProvider);
    final busy = ref.watch(bookingControllerProvider).isLoading;

    return userAsync.when(
      loading:
          () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
      error:
          (e, _) =>
              Scaffold(body: Center(child: Text('Could not load profile: $e'))),
      data: (user) {
        if (user == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final pages = <Widget>[
          const RoomsScreen(),
          const MyBookingsScreen(),
          if (user.isAdmin) const AdminScreen(),
        ];
        final tab = _tab.clamp(0, pages.length - 1);

        return Scaffold(
          appBar: AppBar(
            title: Text(['Rooms', 'My bookings', 'Admin'][tab]),
            actions: [
              Center(child: Text(user.name)),
              IconButton(
                tooltip: 'Log out',
                icon: const Icon(Icons.logout),
                onPressed:
                    () => ref.read(authControllerProvider.notifier).signOut(),
              ),
            ],
            bottom:
                busy
                    ? const PreferredSize(
                      preferredSize: Size.fromHeight(4),
                      child: LinearProgressIndicator(),
                    )
                    : null,
          ),
          body: IndexedStack(index: tab, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.meeting_room),
                label: 'Rooms',
              ),
              const NavigationDestination(
                icon: Icon(Icons.event_note),
                label: 'My bookings',
              ),
              if (user.isAdmin)
                const NavigationDestination(
                  icon: Icon(Icons.admin_panel_settings),
                  label: 'Admin',
                ),
            ],
          ),
        );
      },
    );
  }
}
