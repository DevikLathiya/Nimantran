import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/toast_service.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import 'create_prasang_screen.dart';
import 'event_dashboard_screen.dart';
import 'global_guests_tab.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _compactView = false;

  void _openGlobalGuests(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const _GlobalGuestsScreen()));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PrasangEvent> _filteredEvents(List<PrasangEvent> all, AppUser user) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((e) => e.name.toLowerCase().contains(q) || e.joinCode.toLowerCase().contains(q)).toList();
  }

  ({Color start, Color end, Color badgeBg, Color badgeFg, IconData icon, String tag}) _eventStyle(PrasangEvent event) {
    final lower = event.name.toLowerCase();
    final groupNames = event.cardGroups.map((g) => g.name.toLowerCase()).join(' ');

    if (lower.contains('wed') || lower.contains('marr') || lower.contains('lagn') || groupNames.contains('kankotri') || groupNames.contains('ganesh')) {
      return (
        start: const Color(0xFF5B142A),
        end: const Color(0xFF8B2344),
        badgeBg: const Color(0xFFF9EBEF),
        badgeFg: const Color(0xFF6B1833),
        icon: Icons.favorite_rounded,
        tag: 'Wedding',
      );
    }
    if (lower.contains('engag') || lower.contains('sagai') || groupNames.contains('engagement')) {
      return (
        start: const Color(0xFF7A284B),
        end: const Color(0xFFA83E67),
        badgeBg: const Color(0xFFFCECF2),
        badgeFg: const Color(0xFF8A2C53),
        icon: Icons.diamond_outlined,
        tag: 'Engagement',
      );
    }
    if (lower.contains('birt') || lower.contains('anniv') || lower.contains('vastu') || lower.contains('party')) {
      return (
        start: const Color(0xFF8C5A18),
        end: const Color(0xFFC08328),
        badgeBg: const Color(0xFFFDF4E3),
        badgeFg: const Color(0xFF8C5A18),
        icon: Icons.auto_awesome_rounded,
        tag: 'Celebration',
      );
    }
    return (
      start: const Color(0xFF0F5654),
      end: const Color(0xFF1A7A76),
      badgeBg: const Color(0xFFE6F4F3),
      badgeFg: const Color(0xFF0F5654),
      icon: Icons.celebration_rounded,
      tag: 'Prasang',
    );
  }

  Future<void> _showProfileSheet(BuildContext context, AppStore store, AppUser user, int totalEvents, int totalGuests, int totalSent) async {
    final initial = user.name.trim().isNotEmpty ? user.name.trim()[0].toUpperCase() : 'U';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppTheme.inputBorder, borderRadius: BorderRadius.circular(999)),
              ),
              const SizedBox(height: 20),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.accentGoldLight.withValues(alpha: 0.7), width: 2.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                user.name,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
              ),
              if (user.email.isNotEmpty) ...[const SizedBox(height: 2), Text(user.email, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted))],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                decoration: BoxDecoration(
                  color: AppTheme.softIvory,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.softBorder),
                ),
                child: Row(
                  children: [
                    _profileMiniStat('Prasangs', '$totalEvents'),
                    _thinDivider(),
                    _profileMiniStat('Guests', '$totalGuests'),
                    _thinDivider(),
                    _profileMiniStat('Sent', '$totalSent'),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    store.signOut();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                    backgroundColor: Colors.red.shade50.withValues(alpha: 0.5),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 19),
                  label: const Text('Sign Out / Switch Account'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileMiniStat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
          ),
          Text(label, style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
        ],
      ),
    );
  }

  Widget _thinDivider() => Container(width: 1, height: 28, color: AppTheme.softBorder);

  void _showCreateDialog(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CreatePrasangScreen()));
  }

  Future<void> _showJoinDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(ctx).viewInsets.bottom + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: AppTheme.inputBorder, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.accentGoldSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.35)),
                    ),
                    child: const Icon(Icons.vpn_key_rounded, color: Color(0xFF9A6F1C), size: 21),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Join with Invite Code',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                        ),
                        Text('Enter the 6-digit code shared by the host', style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 10, color: AppTheme.primaryMaroon),
                decoration: InputDecoration(
                  hintText: '••••••',
                  counterText: '',
                  fillColor: AppTheme.softIvory,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppTheme.softBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppTheme.primaryMaroon, width: 1.8),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                      icon: const Icon(Icons.group_add_rounded, size: 19),
                      label: const Text('Join Prasang'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (code == null || code.isEmpty || !context.mounted) return;
    final err = await context.read<AppStore>().joinEventByCode(code);
    if (!context.mounted) return;
    AppToast.show(err ?? 'Joined prasang successfully!', isError: err != null, isSuccess: err == null);
  }

  Future<void> _confirmDeleteEvent(BuildContext context, PrasangEvent event) async {
    final guestCount = event.guests.length;
    final memberCount = event.members.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppTheme.softBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.red.shade200, width: 1.5),
                ),
                child: Icon(Icons.delete_forever_rounded, color: Colors.red.shade700, size: 28),
              ),
              const SizedBox(height: 14),
              const Text(
                'Delete Prasang?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 6),
              const Text(
                'This action is permanent and cannot be undone.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.softIvory,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.softBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      event.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$guestCount ${guestCount == 1 ? 'guest' : 'guests'} • $memberCount ${memberCount == 1 ? 'member' : 'members'} will be removed',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
                      onPressed: () => Navigator.pop(ctx, true),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Delete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await context.read<AppStore>().deleteEvent(event.id);
      if (!context.mounted) return;
      AppToast.show('Deleted "${event.name}".', isSuccess: true);
    } catch (e) {
      if (!context.mounted) return;
      AppToast.show('Could not delete prasang: $e', isError: true);
    }
  }

  Future<void> _copyJoinCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.lightImpact();
    AppToast.show('Join code $code copied!', isSuccess: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final user = store.currentUser!;
    final initial = user.name.trim().isNotEmpty ? user.name.trim()[0].toUpperCase() : 'U';

    final allEvents = store.events;
    final filtered = _filteredEvents(allEvents, user);
    final totalGuests = allEvents.fold<int>(0, (sum, e) => sum + e.guests.length);
    final totalSent = allEvents.fold<int>(0, (sum, e) => sum + e.guests.where((g) => g.fileSent).length);
    final globalCount = store.globalContacts.length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusIcons,
      child: Scaffold(
        backgroundColor: AppTheme.softIvory,
        body: _buildHomeTab(
          context: context,
          store: store,
          user: user,
          initial: initial,
          allEvents: allEvents,
          filtered: filtered,
          totalGuests: totalGuests,
          totalSent: totalSent,
          globalCount: globalCount,
        ),
      ),
    );
  }

  Widget _buildHomeTab({
    required BuildContext context,
    required AppStore store,
    required AppUser user,
    required String initial,
    required List<PrasangEvent> allEvents,
    required List<PrasangEvent> filtered,
    required int totalGuests,
    required int totalSent,
    required int globalCount,
  }) {
    final topPad = MediaQuery.of(context).padding.top;

    return RefreshIndicator(
      color: AppTheme.primaryMaroon,
      backgroundColor: Colors.white,
      edgeOffset: topPad + 20,
      onRefresh: () => store.refreshEvents(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. Sleek Curved Hero Header
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(20, topPad + 14, 20, 24),
              decoration: const BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Stack(
                children: [
                  // Subtle geometric concentric rings decoration
                  const Positioned(
                    right: -36,
                    top: -28,
                    child: IgnorePointer(
                      child: SizedBox(width: 170, height: 170, child: CustomPaint(painter: _HeroRingsPainter())),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Brand + Avatar Row
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 3))],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset('assets/logo.png', fit: BoxFit.cover),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const BrandWordmark(fontSize: 30, letterSpacing: 4),
                          const Spacer(),
                          Material(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => _showProfileSheet(context, store, user, allEvents.length, totalGuests, totalSent),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 14,
                                      backgroundColor: AppTheme.accentGoldLight,
                                      child: Text(
                                        initial,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.primaryMaroonDark),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.white70),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Welcome back, ${user.name.split(' ').first}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: Colors.white, height: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        allEvents.isEmpty ? 'Create your first prasang to begin inviting.' : 'Manage your family invitations together',
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.78)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 16)),

          // 2. Fresh 3-Column Quick Actions Row
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: _freshActionTile(
                      icon: Icons.add_rounded,
                      iconBg: AppTheme.primaryMaroon,
                      iconColor: AppTheme.accentGoldLight,
                      label: 'New Prasang',
                      onTap: () => _showCreateDialog(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _freshActionTile(
                      icon: Icons.vpn_key_rounded,
                      iconBg: AppTheme.accentGoldSoft,
                      iconColor: const Color(0xFF9A6F1C),
                      label: 'Join Code',
                      onTap: () => _showJoinDialog(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _freshActionTile(
                      icon: Icons.contacts_rounded,
                      iconBg: AppTheme.successGreenSoft,
                      iconColor: AppTheme.successGreen,
                      label: globalCount > 0 ? 'Contacts ($globalCount)' : 'Contacts',
                      onTap: () => _openGlobalGuests(context),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Error Banner
          if (store.eventsError != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(store.eventsError!, style: TextStyle(color: Colors.red.shade800, fontSize: 12.5)),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 3. Events Section
          if (allEvents.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
              sliver: SliverToBoxAdapter(
                child: !store.eventsLoaded
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 64),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
                      )
                    : _emptyState(context),
              ),
            )
          else ...[
            // Search & Filters Header
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Your Prasangs',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: AppTheme.textPrimary),
                        ),
                        const Spacer(),
                        // View mode toggle
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.softBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _viewToggleBtn(icon: Icons.view_agenda_outlined, active: !_compactView, onTap: () => setState(() => _compactView = false)),
                              _viewToggleBtn(icon: Icons.format_list_bulleted_rounded, active: _compactView, onTap: () => setState(() => _compactView = true)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (allEvents.length >= 4) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Search prasang name or join code…',
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          fillColor: Colors.white,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppTheme.softBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppTheme.primaryMaroon, width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (filtered.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.softBorder),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.search_off_rounded, size: 38, color: AppTheme.textMuted),
                        const SizedBox(height: 10),
                        const Text(
                          'No matching prasangs',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        const Text('Try clearing your search or switching filters.', style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted)),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                          child: const Text('Clear Search'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 112),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => SizedBox(height: _compactView ? 10 : 14),
                  itemBuilder: (ctx, i) => _compactView ? _compactEventCard(ctx, filtered[i], user) : _modernEventCard(ctx, filtered[i], user),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _freshActionTile({required IconData icon, required Color iconBg, required Color iconColor, required String label, required VoidCallback onTap}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.softBorder),
            boxShadow: AppTheme.softShadow(opacity: 0.04),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _viewToggleBtn({required IconData icon, required bool active, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: active ? AppTheme.primaryMaroonSoft : Colors.transparent, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 17, color: active ? AppTheme.primaryMaroon : AppTheme.textMuted),
      ),
    );
  }

  Widget _modernEventCard(BuildContext context, PrasangEvent event, AppUser user) {
    final style = _eventStyle(event);
    final member = event.memberFor(user.id);
    final isDeactivated = member != null && !member.isActive;
    final canDelete = event.ownerId == user.id || member?.role == MemberRole.admin;

    final total = event.guests.length;
    final sent = event.guests.where((g) => g.fileSent).length;
    final left = (total - sent).clamp(0, total);
    final isComplete = total > 0 && sent >= total;

    final pastel = (bg: const Color(0xFFf4f1e8), line: const Color.fromARGB(255, 255, 255, 255));

    return _TapBounce(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDashboardScreen(eventId: event.id))),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppTheme.softShadow(opacity: 0.075),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: pastel.line,
            width: 1.15,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Fresh non-pink, non-purple pastel header band
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(
                  color: pastel.bg.withValues(alpha: 0.6),
                  border: Border(
                    bottom: BorderSide(color: pastel.line, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    _EventMiniCardPreview(groups: event.cardGroups, accent: style.start, bg: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: AppTheme.textPrimary, height: 1.2),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _copyJoinCode(event.joinCode),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.key_rounded, size: 12, color: style.badgeFg.withValues(alpha: 0.75)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Code ${event.joinCode}',
                                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: style.badgeFg.withValues(alpha: 0.85)),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.copy_rounded, size: 11, color: style.badgeFg.withValues(alpha: 0.65)),
                                  ],
                                ),
                              ),
                              if (isDeactivated || !event.isActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDeactivated ? Colors.red.shade50 : Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    isDeactivated ? 'Deactivated' : 'Closed',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: isDeactivated ? Colors.red.shade700 : Colors.amber.shade900,
                                    ),
                                  ),
                                )
                              else if (isComplete)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.successGreenSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_rounded, size: 11, color: AppTheme.successGreen),
                                      SizedBox(width: 3),
                                      Text(
                                        'All Sent',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.successGreen),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (canDelete)
                      PopupMenuButton<String>(
                        tooltip: 'Options',
                        padding: EdgeInsets.zero,
                        icon: Icon(Icons.more_vert_rounded, size: 20, color: style.badgeFg.withValues(alpha: 0.75)),
                        onSelected: (v) {
                          if (v == 'copy') {
                            _copyJoinCode(event.joinCode);
                          } else if (v == 'delete') {
                            _confirmDeleteEvent(context, event);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem<String>(
                            value: 'copy',
                            height: 40,
                            child: Row(children: [const Icon(Icons.copy_rounded, size: 17), const SizedBox(width: 10), Text('Copy Code (${event.joinCode})')]),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            height: 40,
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red.shade700),
                                const SizedBox(width: 10),
                                Text(
                                  'Delete Prasang',
                                  style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // Clean White Body Stage
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      decoration: BoxDecoration(color: AppTheme.softIvory, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Expanded(child: _stationeryStat('$total', total == 1 ? 'Guest' : 'Guests')),
                          _thinDivider(),
                          Expanded(child: _stationeryStat('$sent', 'Sent')),
                          _thinDivider(),
                          Expanded(child: _stationeryStat('$left', 'Pending')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stationeryStat(String value, String label) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w500, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _compactEventCard(BuildContext context, PrasangEvent event, AppUser user) {
    final style = _eventStyle(event);
    final member = event.memberFor(user.id);
    final sent = event.guests.where((g) => g.fileSent).length;
    final total = event.guests.length;
    final isComplete = total > 0 && sent >= total;
    final canDelete = event.ownerId == user.id || member?.role == MemberRole.admin;

    return _TapBounce(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EventDashboardScreen(eventId: event.id))),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.softBorder),
          boxShadow: AppTheme.softShadow(opacity: 0.045),
        ),
        padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
        child: Row(
          children: [
            _EventMiniCardPreview(groups: event.cardGroups, accent: style.start, bg: style.badgeBg, compact: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, height: 1.2),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${style.tag}  •  #${event.joinCode}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: isComplete ? AppTheme.successGreenSoft : AppTheme.neutralPill, borderRadius: BorderRadius.circular(999)),
              child: Text(
                isComplete ? 'All Sent' : '$sent / $total',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: isComplete ? AppTheme.successGreen : AppTheme.textPrimary),
              ),
            ),
            if (canDelete)
              PopupMenuButton<String>(
                tooltip: 'Options',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_vert_rounded, size: 19, color: AppTheme.textMuted),
                onSelected: (v) {
                  if (v == 'copy') {
                    _copyJoinCode(event.joinCode);
                  } else if (v == 'delete') {
                    _confirmDeleteEvent(context, event);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem<String>(
                    value: 'copy',
                    height: 40,
                    child: Row(children: [const Icon(Icons.copy_rounded, size: 17), const SizedBox(width: 10), Text('Copy Code (${event.joinCode})')]),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    height: 40,
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red.shade700),
                        const SizedBox(width: 10),
                        Text(
                          'Delete Prasang',
                          style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            else
              const Padding(
                padding: EdgeInsets.only(right: 6, left: 2),
                child: Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.textMuted),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.softBorder),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.accentGoldLight.withValues(alpha: 0.7), width: 2.5),
              boxShadow: AppTheme.softShadow(color: AppTheme.primaryMaroon, opacity: 0.22),
            ),
            child: const Icon(Icons.mark_email_unread_rounded, size: 34, color: AppTheme.accentGoldLight),
          ),
          const SizedBox(height: 16),
          const Text(
            'Your Invitation Studio Awaits',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create your first prasang to organize guests, assign invitation cards, and send them smoothly on WhatsApp.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.45, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.softIvory,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.softBorder),
            ),
            child: const Column(
              children: [
                _FeatureHintRow(step: '1', title: 'Add or import guest list', subtitle: 'Sync from Excel or your global directory'),
                SizedBox(height: 12),
                _FeatureHintRow(step: '2', title: 'Upload invitation cards', subtitle: 'PDFs or images for each card category'),
                SizedBox(height: 12),
                _FeatureHintRow(step: '3', title: 'Send & track with family', subtitle: 'Share join code and monitor progress live'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(onPressed: () => _showCreateDialog(context), icon: const Icon(Icons.add_rounded, size: 20), label: const Text('Create Your First Prasang')),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showJoinDialog(context),
              icon: const Icon(Icons.vpn_key_rounded, size: 18),
              label: const Text('Join Using a 6-Digit Code'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureHintRow extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;

  const _FeatureHintRow({required this.step, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(gradient: AppTheme.goldGradient, borderRadius: BorderRadius.circular(9)),
          alignment: Alignment.center,
          child: Text(
            step,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
              ),
              Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TapBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const _TapBounce({required this.child, required this.onTap});

  @override
  State<_TapBounce> createState() => _TapBounceState();
}

class _TapBounceState extends State<_TapBounce> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(scale: _pressed ? 0.97 : 1.0, duration: const Duration(milliseconds: 140), curve: Curves.easeOutCubic, child: widget.child),
    );
  }
}

class _EventMiniCardPreview extends StatelessWidget {
  final List<CardGroupConfig> groups;
  final Color accent;
  final Color bg;
  final bool compact;

  const _EventMiniCardPreview({required this.groups, required this.accent, required this.bg, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final size = compact ? 46.0 : 50.0;
    final colors = [
      for (final g in groups)
        for (final o in g.options) o.color,
    ];
    final isMultiGroup = groups.length >= 2;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      alignment: Alignment.center,
      child: isMultiGroup
          ? SizedBox(
              width: 36,
              height: 36,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: -0.18,
                    child: Transform.translate(
                      offset: const Offset(-5, 1),
                      child: _card(width: 20, height: 26, color: const Color(0xFFFBF5E7), border: AppTheme.accentGold.withValues(alpha: 0.7)),
                    ),
                  ),
                  Transform.rotate(
                    angle: 0.14,
                    child: Transform.translate(
                      offset: const Offset(5, 0),
                      child: _card(
                        width: 20,
                        height: 26,
                        color: Colors.white,
                        border: accent.withValues(alpha: 0.65),
                        child: Icon(Icons.auto_awesome_rounded, size: 9.5, color: accent),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : _card(
              width: 26,
              height: 33,
              color: Colors.white,
              border: accent.withValues(alpha: 0.55),
              child: colors.length <= 1
                  ? Icon(Icons.mail_outline_rounded, size: 12, color: accent)
                  : Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 2.5,
                      runSpacing: 2.5,
                      children: colors
                          .take(6)
                          .map(
                            (c) => Container(
                              width: 4.5,
                              height: 4.5,
                              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                            ),
                          )
                          .toList(),
                    ),
            ),
    );
  }

  Widget _card({required double width, required double height, required Color color, required Color border, Widget? child}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: border, width: 1.1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 3, offset: const Offset(0, 1.5))],
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _HeroRingsPainter extends CustomPainter {
  const _HeroRingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.55, size.height * 0.45);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int i = 1; i <= 4; i++) {
      paint.color = const Color(0xFFE5C67A).withValues(alpha: 0.14 - i * 0.025);
      canvas.drawCircle(center, i * 24.0, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GlobalGuestsScreen extends StatefulWidget {
  const _GlobalGuestsScreen();

  @override
  State<_GlobalGuestsScreen> createState() => _GlobalGuestsScreenState();
}

class _GlobalGuestsScreenState extends State<_GlobalGuestsScreen> {
  final _key = GlobalKey<GlobalGuestsTabState>();

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusIcons,
      child: Scaffold(
        backgroundColor: AppTheme.softIvory,
        body: Column(
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(8, topPad + 8, 12, 14),
              decoration: const BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Global Guests',
                      style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Import Excel',
                    icon: const Icon(Icons.upload_file_outlined, color: Colors.white, size: 21),
                    onPressed: () => _key.currentState?.importFromExcel(),
                  ),
                  Material(
                    borderRadius: BorderRadius.circular(999),
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _key.currentState?.openAddContact(),
                      child: Ink(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(gradient: AppTheme.goldGradient, borderRadius: BorderRadius.circular(999)),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_add_alt_1_rounded, size: 16, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Add',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: GlobalGuestsTab(key: _key)),
          ],
        ),
      ),
    );
  }
}
