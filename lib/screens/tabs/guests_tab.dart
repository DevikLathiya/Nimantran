import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/models.dart';
import '../../services/card_service.dart';
import '../../services/share_service.dart';
import '../../state/app_store.dart';
import '../../theme/app_theme.dart';

enum _StatusFilter { all, unassigned, filePending, callPending, bothDone }

class GuestsTab extends StatefulWidget {
  final PrasangEvent event;
  final EventMember member;

  const GuestsTab({
    super.key,
    required this.event,
    required this.member,
  });

  @override
  State<GuestsTab> createState() => _GuestsTabState();
}

class _GuestsTabState extends State<GuestsTab> {
  static const _uuid = Uuid();
  String _search = '';
  String? _selectedCategory;
  _StatusFilter _statusFilter = _StatusFilter.all;
  bool _selectMode = false;
  final Set<String> _selectedIds = {};

  bool get _canEdit => widget.member.role.canEditGuests && widget.event.isActive;

  List<Guest> get _filteredGuests {
    final q = _search.trim().toLowerCase();
    return widget.event.guests.where((g) {
      if (_selectedCategory != null && g.category != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = g.name.toLowerCase().contains(q) ||
            g.mobile.contains(q) ||
            (g.category ?? '').toLowerCase().contains(q) ||
            (g.note ?? '').toLowerCase().contains(q);
        if (!match) return false;
      }
      switch (_statusFilter) {
        case _StatusFilter.all:
          return true;
        case _StatusFilter.unassigned:
          return g.mainCard == CardType.none && g.card2 == CardType.none;
        case _StatusFilter.filePending:
          return !g.fileSent;
        case _StatusFilter.callPending:
          return !g.callDone;
        case _StatusFilter.bothDone:
          return g.fileSent && g.callDone;
      }
    }).toList();
  }

  Future<void> _openGuestForm([Guest? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final mobileCtrl = TextEditingController(text: existing?.mobile ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    final assignedCtrl = TextEditingController(text: existing?.assignedTo ?? '');
    String? category = existing?.category;
    CardType mainCard = existing?.mainCard ?? CardType.none;
    CardType card2 = existing?.card2 ?? CardType.none;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? 'Add Guest' : 'Edit Guest',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Name *',
                    hintText: 'e.g., Rameshbhai Patel',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: mobileCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number *',
                    hintText: 'e.g., 9876543210',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: category != null && GuestCategories.presets.contains(category)
                      ? category
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Category (Optional)',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None'),
                    ),
                    ...GuestCategories.presets.map(
                      (c) => DropdownMenuItem<String?>(
                        value: c,
                        child: Text(c),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => category = v),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Main Card',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                _cardTypeSegmented(
                  value: mainCard,
                  onChanged: (v) => setModalState(() => mainCard = v),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Card 2 (Limited)',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                _cardTypeSegmented(
                  value: card2,
                  onChanged: (v) => setModalState(() => card2 = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: assignedCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assigned To (Optional)',
                    hintText: 'e.g., Papa / Rahul',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Note (Optional)',
                    hintText: 'e.g., Call in evening',
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (existing != null)
                      TextButton.icon(
                        onPressed: () async {
                          await context
                              .read<AppStore>()
                              .deleteGuest(widget.event.id, existing.id);
                          if (ctx.mounted) Navigator.pop(ctx, false);
                        },
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        label: const Text('Delete', style: TextStyle(color: Colors.red)),
                      ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty ||
                            mobileCtrl.text.trim().isEmpty) {
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final guest = (existing ??
            Guest(
              id: _uuid.v4(),
              name: '',
              mobile: '',
            ))
        .copyWith(
      name: nameCtrl.text.trim(),
      mobile: Guest.normalizeMobile(mobileCtrl.text.trim()),
      category: category,
      clearCategory: category == null,
      mainCard: mainCard,
      card2: card2,
      note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
      clearNote: noteCtrl.text.trim().isEmpty,
      assignedTo: assignedCtrl.text.trim().isEmpty ? null : assignedCtrl.text.trim(),
      clearAssignedTo: assignedCtrl.text.trim().isEmpty,
    );
    await context.read<AppStore>().addOrUpdateGuest(widget.event.id, guest);
  }

  Future<void> _showBulkAssignDialog() async {
    CardType? mainCard;
    CardType? card2;

    final apply = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Set Cards (${_selectedIds.length} guests)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Main Card', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<CardType?>(
                initialValue: mainCard,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Keep unchanged')),
                  ...CardType.values.map(
                    (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                  ),
                ],
                onChanged: (v) => setDialogState(() => mainCard = v),
              ),
              const SizedBox(height: 12),
              const Text('Card 2 (Limited)',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<CardType?>(
                initialValue: card2,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Keep unchanged')),
                  ...CardType.values.map(
                    (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                  ),
                ],
                onChanged: (v) => setDialogState(() => card2 = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );

    if (apply != true || !mounted) return;
    await context.read<AppStore>().bulkAssignCards(
          eventId: widget.event.id,
          guestIds: _selectedIds,
          mainCard: mainCard,
          card2: card2,
        );
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _sendInvitation(Guest guest) async {
    final slots = guest.requiredCardSlots;
    final message = widget.event.messageTemplate
        .replaceAll('{name}', guest.name);
    final store = context.read<AppStore>();

    if (slots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select Main Card or Card 2 (Sajode/Sarvo) first.'),
        ),
      );
      return;
    }

    try {
      final paths = <String>[];
      for (final slot in slots) {
        final asset = widget.event.cards[slot]!;
        if (!asset.isConfigured) {
          throw Exception(
            '${slot.label} is not set yet. Open the Cards tab to upload, paste a Drive link, or pick offline.',
          );
        }
        final resolved = await CardService.ensureLocalFile(
          eventId: widget.event.id,
          asset: asset,
        );
        if (resolved.localPath != asset.localPath) {
          await store.updateCardAsset(widget.event.id, resolved);
        }
        if (resolved.localPath != null) {
          paths.add(resolved.localPath!);
        }
      }

      if (paths.isNotEmpty) {
        await ShareService.shareFiles(filePaths: paths, message: message);
        await store.toggleFileSent(widget.event.id, guest.id, true);
      } else {
        await ShareService.openWhatsAppChat(
          mobile: guest.mobile,
          message: message,
        );
      }
    } catch (e) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Card Not Ready'),
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ShareService.openWhatsAppChat(
                  mobile: guest.mobile,
                  message: message,
                );
              },
              child: const Text('Open Chat Only'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _callGuest(Guest guest) async {
    try {
      await ShareService.callNumber(guest.mobile);
      if (!mounted || guest.callDone) return;
      final markDone = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Mark Call Done?'),
          content: Text('Mark call done for ${guest.name}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not Yet'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yes, Done'),
            ),
          ],
        ),
      );
      if (markDone == true && mounted) {
        await context
            .read<AppStore>()
            .toggleCallDone(widget.event.id, guest.id, true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.event.guests;
    final filtered = _filteredGuests;
    final mainSajode = all.where((g) => g.mainCard == CardType.sajode).length;
    final mainSarvo = all.where((g) => g.mainCard == CardType.sarvo).length;
    final card2Sajode = all.where((g) => g.card2 == CardType.sajode).length;
    final card2Sarvo = all.where((g) => g.card2 == CardType.sarvo).length;
    final fileSentCount = all.where((g) => g.fileSent).length;
    final callDoneCount = all.where((g) => g.callDone).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _canEdit && !_selectMode
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.primaryMaroon,
              foregroundColor: Colors.white,
              onPressed: () => _openGuestForm(),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add Guest'),
            )
          : null,
      body: Column(
        children: [
          // Summary Strip
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _summaryText('Total', '${all.length}'),
                    _summaryText('Main', 'Sajode $mainSajode • Sarvo $mainSarvo'),
                    _summaryText('Card 2', 'Sajode $card2Sajode • Sarvo $card2Sarvo'),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _summaryText('File Sent', '$fileSentCount/${all.length}',
                        color: AppTheme.successGreen),
                    _summaryText('Call Done', '$callDoneCount/${all.length}',
                        color: AppTheme.infoBlue),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.softBorder),

          // Bulk Action Bar
          if (_selectMode)
            Container(
              color: AppTheme.primaryMaroon.withValues(alpha: 0.08),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Text(
                    '${_selectedIds.length} selected',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (_selectedIds.length == filtered.length) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds
                            ..clear()
                            ..addAll(filtered.map((g) => g.id));
                        }
                      });
                    },
                    child: const Text('Select All'),
                  ),
                  ElevatedButton(
                    onPressed: _selectedIds.isEmpty ? null : _showBulkAssignDialog,
                    child: const Text('Set Cards'),
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _selectMode = false;
                      _selectedIds.clear();
                    }),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),

          // Search + Filters
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search name, mobile, note...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                if (_canEdit && !_selectMode) ...[
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Bulk Select & Assign Cards',
                    onPressed: () => setState(() => _selectMode = true),
                    icon: const Icon(Icons.checklist_rounded),
                  ),
                ],
              ],
            ),
          ),

          // Category chips
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _filterChip(
                  label: 'All',
                  selected: _selectedCategory == null,
                  onTap: () => setState(() => _selectedCategory = null),
                ),
                ...GuestCategories.presets.map(
                  (c) => _filterChip(
                    label: c,
                    selected: _selectedCategory == c,
                    onTap: () => setState(() => _selectedCategory = c),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Status chips
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _statusChip('All Status', _StatusFilter.all),
                _statusChip('Unassigned', _StatusFilter.unassigned),
                _statusChip('File Pending', _StatusFilter.filePending),
                _statusChip('Call Pending', _StatusFilter.callPending),
                _statusChip('Both Done', _StatusFilter.bothDone),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Guest Cards List
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'No matching guests.',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _buildGuestCard(filtered[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestCard(Guest guest) {
    final store = context.read<AppStore>();
    final selected = _selectedIds.contains(guest.id);

    return Card(
      color: selected ? AppTheme.primaryMaroon.withValues(alpha: 0.05) : Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onLongPress: _canEdit
            ? () => setState(() {
                  _selectMode = true;
                  _selectedIds.add(guest.id);
                })
            : null,
        onTap: _selectMode
            ? () => setState(() {
                  if (selected) {
                    _selectedIds.remove(guest.id);
                  } else {
                    _selectedIds.add(guest.id);
                  }
                })
            : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_selectMode)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Checkbox(
                        value: selected,
                        onChanged: (v) => setState(() {
                          if (v == true) {
                            _selectedIds.add(guest.id);
                          } else {
                            _selectedIds.remove(guest.id);
                          }
                        }),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          guest.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            guest.mobile,
                            if (guest.category != null && guest.category!.isNotEmpty)
                              guest.category!,
                          ].join('  •  '),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        if (guest.note != null && guest.note!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              'Note: ${guest.note}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_canEdit)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Edit Guest',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onPressed: () => _openGuestForm(guest),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // 1-tap Main Card selector
              _inlineCardRow(
                label: 'Main:',
                value: guest.mainCard,
                enabled: _canEdit,
                onChanged: (v) => store.addOrUpdateGuest(
                  widget.event.id,
                  guest.copyWith(mainCard: v),
                ),
              ),
              const SizedBox(height: 6),

              // 1-tap Card 2 selector
              _inlineCardRow(
                label: 'Card 2:',
                value: guest.card2,
                enabled: _canEdit,
                onChanged: (v) => store.addOrUpdateGuest(
                  widget.event.id,
                  guest.copyWith(card2: v),
                ),
              ),
              const SizedBox(height: 10),

              // 2 Independent Status Checkboxes
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _statusToggleChip(
                    label: 'File Sent',
                    checked: guest.fileSent,
                    activeColor: AppTheme.successGreen,
                    onTap: widget.event.isActive
                        ? () => store.toggleFileSent(
                              widget.event.id,
                              guest.id,
                              !guest.fileSent,
                            )
                        : null,
                  ),
                  _statusToggleChip(
                    label: 'Call Done',
                    checked: guest.callDone,
                    activeColor: AppTheme.infoBlue,
                    onTap: widget.event.isActive
                        ? () => store.toggleCallDone(
                              widget.event.id,
                              guest.id,
                              !guest.callDone,
                            )
                        : null,
                  ),
                ],
              ),

              if (guest.sentBy != null || guest.calledBy != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    [
                      if (guest.sentBy != null) 'Sent by ${guest.sentBy}',
                      if (guest.calledBy != null) 'Called by ${guest.calledBy}',
                    ].join('  •  '),
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                  ),
                ),

              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _callGuest(guest),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: const Text('Call'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _sendInvitation(guest),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        guest.requiredCardSlots.length == 2
                            ? 'Send 2 Cards'
                            : guest.requiredCardSlots.length == 1
                                ? 'Send Card'
                                : 'Select Card',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inlineCardRow({
    required String label,
    required CardType value,
    required bool enabled,
    required ValueChanged<CardType> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: 6,
            children: CardType.values.map((t) {
              final selected = value == t;
              return ChoiceChip(
                label: Text(
                  t.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : AppTheme.textPrimary,
                  ),
                ),
                selected: selected,
                selectedColor: t == CardType.none
                    ? Colors.grey.shade600
                    : AppTheme.primaryMaroon,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                showCheckmark: false,
                onSelected: enabled ? (_) => onChanged(t) : null,
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _cardTypeSegmented({
    required CardType value,
    required ValueChanged<CardType> onChanged,
  }) {
    return SegmentedButton<CardType>(
      segments: CardType.values
          .map((t) => ButtonSegment(value: t, label: Text(t.label)))
          .toList(),
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }

  Widget _statusToggleChip({
    required String label,
    required bool checked,
    required Color activeColor,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: checked ? activeColor.withValues(alpha: 0.14) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: checked ? activeColor : AppTheme.softBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              checked ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              size: 16,
              color: checked ? activeColor : AppTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: checked ? activeColor : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryText(String label, String value, {Color? color}) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
        children: [
          TextSpan(text: '$label: '),
          TextSpan(
            text: value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: color ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: AppTheme.primaryMaroon.withValues(alpha: 0.15),
        visualDensity: VisualDensity.compact,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _statusChip(String label, _StatusFilter filter) {
    final selected = _statusFilter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 11.5)),
        selected: selected,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _statusFilter = filter),
      ),
    );
  }
}
