import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/toast_service.dart';
import '../../state/app_store.dart';
import '../../theme/app_theme.dart';

class TeamTab extends StatelessWidget {
  final PrasangEvent event;
  final EventMember currentMember;

  const TeamTab({
    super.key,
    required this.event,
    required this.currentMember,
  });

  bool get _isAdmin => currentMember.role.canManageTeam;

  Future<void> _showAddMemberDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    MemberRole role = MemberRole.sender;

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Team Member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g., Mama',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Email (Optional)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<MemberRole>(
                initialValue: role,
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(14),
                elevation: 8,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.textMuted,
                ),
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(labelText: 'Role'),
                items: MemberRole.values
                    .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                    .toList(),
                onChanged: (v) => setDialogState(() => role = v ?? role),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (added != true || !context.mounted) return;
    await context.read<AppStore>().addDemoMember(
          eventId: event.id,
          name: nameCtrl.text,
          email: emailCtrl.text,
          role: role,
        );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        // Luxury Invite Pass Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: AppTheme.heroGradient,
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppTheme.softShadow(
              color: AppTheme.primaryMaroon,
              opacity: 0.22,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.accentGoldLight.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.vpn_key_rounded,
                  color: AppTheme.accentGoldLight,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PRASANG INVITE CODE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      event.joinCode,
                      style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: 4.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: event.joinCode),
                    );
                    HapticFeedback.lightImpact();
                    if (!context.mounted) return;
                    AppToast.show('Join code copied!', isSuccess: true);
                  },
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppTheme.goldGradient,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded, size: 15, color: Colors.white),
                        SizedBox(width: 5),
                        Text(
                          'Copy',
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
        const SizedBox(height: 20),
        Row(
          children: [
            const Text(
              'Team Members',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const Spacer(),
            if (_isAdmin)
              Material(
                color: AppTheme.primaryMaroonSoft,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _showAddMemberDialog(context),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_add_outlined,
                          size: 15,
                          color: AppTheme.primaryMaroon,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Add Member',
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryMaroon,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.softBorder, width: 1.05),
            boxShadow: AppTheme.softShadow(opacity: 0.045),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (int idx = 0; idx < event.members.length; idx++) ...[
                if (idx > 0)
                  const Divider(
                    height: 1,
                    indent: 66,
                    color: AppTheme.softBorder,
                  ),
                Builder(
                  builder: (_) {
                    final m = event.members[idx];
                    final isOwner = m.userId == event.ownerId;
                    final isYou = m.userId == currentMember.userId;
                    final (roleColor, roleBg) = switch (m.role) {
                      MemberRole.admin => (
                          AppTheme.primaryMaroon,
                          AppTheme.primaryMaroonSoft,
                        ),
                      MemberRole.manager => (
                          const Color(0xFF9A6F1C),
                          AppTheme.accentGoldSoft,
                        ),
                      MemberRole.sender => (
                          AppTheme.successGreen,
                          AppTheme.successGreenSoft,
                        ),
                    };
                    final canManageMember = _isAdmin && !isOwner;
                    final accessText = !m.isActive
                        ? 'Deactivated'
                        : isOwner
                            ? 'Event Owner'
                            : switch (m.role) {
                                MemberRole.admin => 'Admin • Full Access',
                                MemberRole.manager => 'Manager • Guests & Excel',
                                MemberRole.sender => 'Sender • Send & Call',
                              };

                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: m.isActive
                                      ? roleBg
                                      : AppTheme.neutralPill,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  m.name.isNotEmpty
                                      ? m.name[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: m.isActive
                                        ? roleColor
                                        : AppTheme.textMuted,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: m.isActive
                                        ? AppTheme.successGreen
                                        : Colors.red.shade600,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        m.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.8,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (isYou) ...[
                                      const SizedBox(width: 6),
                                      _miniPill(
                                        'You',
                                        AppTheme.textPrimary,
                                        AppTheme.neutralPill,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1.5),
                                Text(
                                  accessText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    fontWeight: FontWeight.w500,
                                    color: m.isActive
                                        ? AppTheme.textMuted
                                        : Colors.red.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (canManageMember) ...[
                            Container(
                              height: 30,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.softIvory,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: DropdownButton<MemberRole>(
                                value: m.role,
                                isDense: true,
                                dropdownColor: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                elevation: 8,
                                underline: const SizedBox.shrink(),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: AppTheme.primaryMaroon,
                                ),
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                                items: MemberRole.values
                                    .map(
                                      (r) => DropdownMenuItem(
                                        value: r,
                                        child: Text(r.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (role) {
                                  if (role != null) {
                                    store.updateMemberRole(
                                      event.id,
                                      m.userId,
                                      role,
                                    );
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: () => store.setMemberActive(
                                event.id,
                                m.userId,
                                !m.isActive,
                              ),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: m.isActive
                                      ? AppTheme.successGreenSoft
                                      : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(
                                  m.isActive
                                      ? Icons.check_rounded
                                      : Icons.block_rounded,
                                  size: 16,
                                  color: m.isActive
                                      ? AppTheme.successGreen
                                      : Colors.red.shade700,
                                ),
                              ),
                            ),
                          ] else
                            _miniPill(
                              isOwner ? 'Owner' : m.role.label,
                              isOwner ? const Color(0xFF9A6F1C) : roleColor,
                              isOwner ? AppTheme.accentGoldSoft : roleBg,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _miniPill(String label, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
