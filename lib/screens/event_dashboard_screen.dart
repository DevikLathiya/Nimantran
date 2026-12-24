import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final _guestsTabKey = GlobalKey<GuestsTabState>();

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

    final error = store.eventError(widget.eventId);
    if (error != null && event.members.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(event.name)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded,
                    size: 52, color: Colors.red.shade700),
                const SizedBox(height: 14),
                const Text(
                  'Could not load prasang',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  children: [
                    ElevatedButton(
                      onPressed: () =>
                          store.watchEvent(widget.eventId, force: true),
                      child: const Text('Retry'),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (event.members.isEmpty) {
      if (!store.isMembersLoaded(widget.eventId)) {
        return Scaffold(
          appBar: AppBar(title: Text(event.name)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(event.name)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.group_off_outlined,
                    size: 52, color: AppTheme.textMuted),
                const SizedBox(height: 14),
                const Text(
                  'Member record missing',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This prasang was created before its admin member entry was saved. '
                  'Publish the updated firestore.rules and create a new prasang, or retry.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textMuted),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  children: [
                    ElevatedButton(
                      onPressed: () =>
                          store.watchEvent(widget.eventId, force: true),
                      child: const Text('Retry'),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
                Icon(Icons.lock_outline_rounded,
                    size: 56, color: Colors.red.shade700),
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

    final showExcelTab = member.role.canImportExport || store.isAppOwner;
    final tabs = [
      GuestsTab(
        key: _guestsTabKey,
        event: event,
        member: member,
        onOpenCards: () => setState(() => _tabIndex = 1),
      ),
      CardsTab(event: event, member: member),
      _ManageTab(
        event: event,
        member: member,
        showExcel: showExcelTab,
      ),
    ];
    final safeTabIndex = _tabIndex.clamp(0, tabs.length - 1);

    final topPad = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusIcons,
      child: Scaffold(
        backgroundColor: AppTheme.softIvory,
        body: Column(
          children: [
            // Clean Luxury Gradient Header
            Container(
              padding: EdgeInsets.fromLTRB(8, topPad + 8, 14, 14),
              decoration: const BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(22),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            event.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              height: 1.2,
                            ),
                          ),
                        ),
                        if (!event.isActive) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade400
                                  .withValues(alpha: 0.24),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Closed',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.amber.shade200,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (safeTabIndex == 0 &&
                      member.role.canEditGuests &&
                      event.isActive)
                    Material(
                      borderRadius: BorderRadius.circular(999),
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () =>
                            _guestsTabKey.currentState?.openAddGuest(),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: AppTheme.goldGradient,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Add',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Tab Body with smooth crossfade
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                child: KeyedSubtree(
                  key: ValueKey<int>(safeTabIndex),
                  child: tabs[safeTabIndex],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Container(
              height: 54,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF210E16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                boxShadow: AppTheme.softShadow(
                  color: const Color(0xFF1A070D),
                  opacity: 0.26,
                ),
              ),
              child: LayoutBuilder(
                builder: (_, constraints) {
                  final itemWidth = constraints.maxWidth / 3;
                  return Stack(
                    children: [
                      // Smooth sliding gold indicator pill
                      AnimatedAlign(
                        alignment: Alignment(
                          -1.0 + (safeTabIndex * 1.0),
                          0,
                        ),
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        child: Container(
                          width: itemWidth,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            gradient: AppTheme.goldGradient,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _navPill(
                            index: 0,
                            current: safeTabIndex,
                            icon: Icons.people_outline_rounded,
                            selectedIcon: Icons.people_rounded,
                            label: 'Guests',
                          ),
                          _navPill(
                            index: 1,
                            current: safeTabIndex,
                            icon: Icons.style_outlined,
                            selectedIcon: Icons.style_rounded,
                            label: 'Cards',
                          ),
                          _navPill(
                            index: 2,
                            current: safeTabIndex,
                            icon: showExcelTab
                                ? Icons.dashboard_customize_outlined
                                : Icons.groups_outlined,
                            selectedIcon: showExcelTab
                                ? Icons.dashboard_customize_rounded
                                : Icons.groups_rounded,
                            label: showExcelTab ? 'Manage' : 'Team',
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _navPill({
    required int index,
    required int current,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
  }) {
    final active = index == current;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _tabIndex = index),
        child: SizedBox(
          height: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: active ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: Icon(
                  active ? selectedIcon : icon,
                  size: 20,
                  color: active ? Colors.white : Colors.white60,
                ),
              ),
              const SizedBox(height: 1),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? Colors.white : Colors.white70,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManageTab extends StatefulWidget {
  final PrasangEvent event;
  final EventMember member;
  final bool showExcel;

  const _ManageTab({
    required this.event,
    required this.member,
    required this.showExcel,
  });

  @override
  State<_ManageTab> createState() => _ManageTabState();
}

class _ManageTabState extends State<_ManageTab> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    if (!widget.showExcel) {
      return TeamTab(
        event: widget.event,
        currentMember: widget.member,
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.softBorder),
              boxShadow: AppTheme.softShadow(opacity: 0.03),
            ),
            child: LayoutBuilder(
              builder: (_, constraints) {
                final itemWidth = constraints.maxWidth / 2;
                return Stack(
                  children: [
                    AnimatedAlign(
                      alignment: Alignment(_section == 0 ? -1.0 : 1.0, 0),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      child: Container(
                        width: itemWidth,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryMaroon,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        _segment(
                          index: 0,
                          icon: Icons.groups_rounded,
                          label: 'Team (${widget.event.members.length})',
                        ),
                        _segment(
                          index: 1,
                          icon: Icons.table_view_rounded,
                          label: 'Excel & Backup',
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutCubic,
            child: _section == 0
                ? KeyedSubtree(
                    key: const ValueKey('manage_team'),
                    child: TeamTab(
                      event: widget.event,
                      currentMember: widget.member,
                    ),
                  )
                : KeyedSubtree(
                    key: const ValueKey('manage_excel'),
                    child: MoreTab(
                      event: widget.event,
                      member: widget.member,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _segment({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final active = _section == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _section = index),
        child: SizedBox(
          height: 36,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? AppTheme.accentGoldLight : AppTheme.textMuted,
              ),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppTheme.textPrimary,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
