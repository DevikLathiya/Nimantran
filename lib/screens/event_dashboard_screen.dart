import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_store.dart';
import '../../theme/app_theme.dart';
import 'tabs/cards_tab.dart';
import 'tabs/guests_tab.dart';
import 'tabs/more_tab.dart';
import 'tabs/team_tab.dart';

class EventDashboardScreen extends StatefulWidget {
  final String eventId;

  const EventDashboardScreen({super.key, required this.eventId});

  @override
  State<EventDashboardScreen> createState() => _EventDashboardScreenState();
}

class _EventDashboardScreenState extends State<EventDashboardScreen> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppStore>().watchEvent(widget.eventId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final event = store.eventById(widget.eventId);
    final user = store.currentUser;

    if (event == null || user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Prasang')),
        body: const Center(child: Text('Prasang not found.')),
      );
    }

    if (event.members.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(event.name)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final member = event.memberFor(user.id) ??
        EventMember(
          userId: user.id,
          name: user.name,
          email: user.email,
          role: MemberRole.sender,
          isActive: false,
          joinedAt: DateTime.now(),
        );

    if (!member.isActive) {
      return Scaffold(
        appBar: AppBar(title: Text(event.name)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 56, color: Colors.red.shade700),
                const SizedBox(height: 14),
                const Text(
                  'Access Deactivated',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your access to "${event.name}" has been deactivated by the admin. '
                  'Your past Sent/Called history is kept safe.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to My Prasang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final tabs = [
      GuestsTab(event: event, member: member),
      CardsTab(event: event, member: member),
      TeamTab(event: event, currentMember: member),
      MoreTab(event: event, member: member),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(event.name, style: const TextStyle(fontSize: 17)),
            Text(
              '${member.role.label} • ${event.isActive ? 'Active' : 'Closed'}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Guests',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style),
            label: 'Cards',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Team',
          ),
          NavigationDestination(
            icon: Icon(Icons.table_view_outlined),
            selectedIcon: Icon(Icons.table_view),
            label: 'Excel',
          ),
        ],
      ),
    );
  }
}
