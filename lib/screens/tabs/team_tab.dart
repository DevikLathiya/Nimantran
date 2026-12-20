import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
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
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: AppTheme.primaryMaroon.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Prasang Join Code',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event.joinCode,
                        style: const TextStyle(
                          fontSize: 28,
                          letterSpacing: 4,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryMaroon,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.primaryMaroon,
                    foregroundColor: Colors.white,
                  ),
                  tooltip: 'Copy Join Code',
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: event.joinCode));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Join code copied!')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Members & Access',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            if (_isAdmin)
              TextButton.icon(
                onPressed: () => _showAddMemberDialog(context),
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Add'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Turn off the switch to deactivate a member after sending. Their past Sent/Called history stays safe.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 10),
        ...event.members.map((m) {
          final isOwner = m.userId == event.ownerId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: m.isActive
                          ? AppTheme.primaryMaroon.withValues(alpha: 0.14)
                          : Colors.grey.shade200,
                      child: Text(
                        m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: m.isActive
                              ? AppTheme.primaryMaroon
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name + (isOwner ? ' (Owner)' : ''),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            m.isActive ? 'Active • ${m.role.label}' : 'Deactivated',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: m.isActive
                                  ? AppTheme.successGreen
                                  : Colors.red.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isAdmin && !isOwner) ...[
                      DropdownButton<MemberRole>(
                        value: m.role,
                        underline: const SizedBox.shrink(),
                        items: MemberRole.values
                            .map((r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(r.label,
                                      style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (role) {
                          if (role != null) {
                            store.updateMemberRole(event.id, m.userId, role);
                          }
                        },
                      ),
                      const SizedBox(width: 4),
                      Switch(
                        value: m.isActive,
                        activeThumbColor: AppTheme.successGreen,
                        onChanged: (val) =>
                            store.setMemberActive(event.id, m.userId, val),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
