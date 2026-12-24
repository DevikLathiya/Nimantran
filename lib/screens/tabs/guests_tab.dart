import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/models.dart';
import '../../services/card_service.dart';
import '../../services/gujarati_search.dart';
import '../../services/share_service.dart';
import '../../services/toast_service.dart';
import '../../state/app_store.dart';
import '../../theme/app_theme.dart';

enum _StatusFilter { all, unassigned, filePending, callPending, bothDone }

class GuestsTab extends StatefulWidget {
  final PrasangEvent event;
  final EventMember member;
  final VoidCallback? onOpenCards;

  const GuestsTab({
    super.key,
    required this.event,
    required this.member,
    this.onOpenCards,
  });

  @override
  State<GuestsTab> createState() => GuestsTabState();
}

class GuestsTabState extends State<GuestsTab> {
  static const _uuid = Uuid();
  String _search = '';
  String? _selectedCategory;
  _StatusFilter _statusFilter = _StatusFilter.all;
  bool _selectMode = false;
  bool _compactView = true;
  bool _showSummaryDetails = false;
  final Set<String> _selectedIds = {};

  void openAddGuest() => _openGuestForm();

  void openPickFromGlobalGuests() => _pickFromGlobalGuests();

  Future<void> _pickFromGlobalGuests() async {
    final store = context.read<AppStore>();
    final existingMobiles = widget.event.guests
        .map((g) => Guest.normalizeMobile(g.mobile))
        .where((m) => m.isNotEmpty)
        .toSet();
    final available = store.globalContacts.where((c) {
      final norm = Guest.normalizeMobile(c.mobile);
      return norm.isEmpty || !existingMobiles.contains(norm);
    }).toList();

    if (available.isEmpty) {
      AppToast.show('All Global Guests are already in this prasang.');
      return;
    }

    String query = '';
    final selected = <int>{for (int i = 0; i < available.length; i++) i};

    final chosen = await showModalBottomSheet<List<GlobalContact>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = query.trim().toLowerCase();
          final visible = <MapEntry<int, GlobalContact>>[];
          for (int i = 0; i < available.length; i++) {
            final c = available[i];
            if (q.isEmpty ||
                GujaratiSearch.matchesAny([c.name, c.mobile, c.category], q)) {
              visible.add(MapEntry(i, c));
            }
          }
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.78,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Add from Global Guests (${selected.length}/${available.length})',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            if (selected.length == available.length) {
                              selected.clear();
                            } else {
                              selected.addAll(
                                List.generate(available.length, (i) => i),
                              );
                            }
                          });
                        },
                        child: const Text('Toggle All'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search contacts...',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                    onChanged: (v) => setSheetState(() => query = v),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (_, i) {
                      final entry = visible[i];
                      final checked = selected.contains(entry.key);
                      return CheckboxListTile(
                        value: checked,
                        title: Text(entry.value.name),
                        subtitle: Text(
                          [
                            Guest.formatMobile(entry.value.mobile),
                            if (entry.value.category != null &&
                                entry.value.category!.isNotEmpty)
                              entry.value.category!,
                          ].join(' • '),
                        ),
                        onChanged: (v) => setSheetState(() {
                          if (v == true) {
                            selected.add(entry.key);
                          } else {
                            selected.remove(entry.key);
                          }
                        }),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: selected.isEmpty
                          ? null
                          : () {
                              final list =
                                  selected.map((i) => available[i]).toList();
                              Navigator.pop(ctx, list);
                            },
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: Text('Add ${selected.length} Guest(s)'),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (chosen == null || chosen.isEmpty || !mounted) return;
    final added = await store.addGlobalContactsToEvent(widget.event.id, chosen);
    if (!mounted) return;
    AppToast.show('Added $added guest(s) from Global Guests.', isSuccess: true);
  }

  bool get _canEdit => widget.member.role.canEditGuests && widget.event.isActive;

  List<Guest> get _filteredGuests {
    final q = _search.trim().toLowerCase();
    return widget.event.guests.where((g) {
      if (_selectedCategory != null && g.category != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = GujaratiSearch.matchesAny(
          [g.name, g.mobile, g.category, g.note, g.assignedTo],
          q,
        );
        if (!match) return false;
      }
      switch (_statusFilter) {
        case _StatusFilter.all:
          return true;
        case _StatusFilter.unassigned:
          return g.resolveCards(widget.event.cardGroups).isEmpty;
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
    final mobileCtrl = TextEditingController(
      text: Guest.normalizeMobile(existing?.mobile ?? ''),
    );
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    final assignedCtrl = TextEditingController(text: existing?.assignedTo ?? '');
    String? category = existing?.category;
    final selectableGroups = widget.event.selectableGroups;
    final selections = <String, String?>{
      for (final g in selectableGroups)
        g.id: existing?.optionIdForGroup(g.id),
    };

    String? formError;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.88,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.inputBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryMaroonSoft,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            existing == null
                                ? Icons.person_add_alt_1_rounded
                                : Icons.edit_outlined,
                            color: AppTheme.primaryMaroon,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            existing == null ? 'Add Guest' : 'Edit Guest',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(ctx, false),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (existing == null &&
                              context.read<AppStore>().globalContacts.isNotEmpty) ...[
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.pop(ctx, false);
                                  _pickFromGlobalGuests();
                                },
                                icon: const Icon(Icons.contacts_outlined, size: 17),
                                label: Text(
                                  'Pick from Global Guests (${context.read<AppStore>().globalContacts.length})',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextField(
                            controller: nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Guest Name *',
                              hintText: 'e.g., Rameshbhai Patel',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: mobileCtrl,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            enableInteractiveSelection: true,
                            inputFormatters: const [_IndianMobileFormatter()],
                            onChanged: (_) => setModalState(() {
                              if (formError != null) formError = null;
                            }),
                            decoration: InputDecoration(
                              labelText: 'Mobile Number *',
                              hintText: '9876543210',
                              prefixIcon: const Icon(Icons.phone_outlined),
                              prefixText: '+91 ',
                              suffixIcon: Builder(
                                builder: (_) {
                                  final norm =
                                      Guest.normalizeMobile(mobileCtrl.text);
                                  if (norm.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  final valid = Guest.isValidMobile(norm);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${norm.length}/10',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: valid
                                                ? AppTheme.successGreen
                                                : AppTheme.textMuted,
                                          ),
                                        ),
                                        if (valid) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.check_circle_rounded,
                                            size: 16,
                                            color: AppTheme.successGreen,
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String?>(
                            initialValue: category != null &&
                                    GuestCategories.presets.contains(category)
                                ? category
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              prefixIcon: Icon(Icons.label_outline_rounded),
                            ),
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
                            onChanged: (v) =>
                                setModalState(() => category = v),
                          ),
                          if (selectableGroups.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ...selectableGroups.map((group) {
                              final currentVal = selections[group.id];
                                if (group.options.length <= 3) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 84,
                                          child: Text(
                                            group.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _dynamicOptionSegmented(
                                            group: group,
                                            value: currentVal,
                                            onChanged: (v) => setModalState(
                                              () => selections[group.id] = v,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        group.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      DropdownButtonFormField<String?>(
                                        initialValue:
                                            group.optionById(currentVal) != null
                                                ? currentVal
                                                : null,
                                        isExpanded: true,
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
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(Icons.style_outlined),
                                        ),
                                        items: [
                                          const DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('None'),
                                          ),
                                          ...group.options.map(
                                            (opt) => DropdownMenuItem<String?>(
                                              value: opt.id,
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration: BoxDecoration(
                                                      color: opt.color,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      opt.label,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) => setModalState(
                                          () => selections[group.id] = v,
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }),
                          ],
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: assignedCtrl,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Assigned To',
                                    hintText: 'Optional',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: noteCtrl,
                                  textInputAction: TextInputAction.done,
                                  decoration: const InputDecoration(
                                    labelText: 'Note',
                                    hintText: 'Optional',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (formError != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              formError!,
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        if (existing != null)
                          TextButton.icon(
                            onPressed: () async {
                              await context
                                  .read<AppStore>()
                                  .deleteGuest(widget.event.id, existing.id);
                              if (ctx.mounted) Navigator.pop(ctx, false);
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Color(0xFFC62828),
                              size: 20,
                            ),
                            label: const Text(
                              'Delete',
                              style: TextStyle(color: Color(0xFFC62828)),
                            ),
                          ),
                        const Spacer(),
                        OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.textPrimary,
                            minimumSize: const Size(84, 44),
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () {
                            if (nameCtrl.text.trim().isEmpty) {
                              setModalState(
                                () => formError = 'Please enter guest name.',
                              );
                              return;
                            }
                            final mobileErr =
                                Guest.validateMobile(mobileCtrl.text);
                            if (mobileErr != null) {
                              setModalState(() => formError = mobileErr);
                              return;
                            }
                            final normMobile =
                                Guest.normalizeMobile(mobileCtrl.text);
                            final duplicate = widget.event.guests.where((g) {
                              if (g.id == existing?.id) return false;
                              return Guest.normalizeMobile(g.mobile) ==
                                  normMobile;
                            }).firstOrNull;
                            if (duplicate != null) {
                              setModalState(
                                () => formError =
                                    'Number already exists for ${duplicate.name}.',
                              );
                              return;
                            }
                            Navigator.pop(ctx, true);
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(116, 44),
                          ),
                          child: Text(
                            existing == null ? 'Save Guest' : 'Update',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final assignedMap = Map<String, String>.from(existing?.assignedCards ?? {});
    for (final g in selectableGroups) {
      final v = selections[g.id];
      if (v == null || v.isEmpty) {
        assignedMap.remove(g.id);
      } else {
        assignedMap[g.id] = v;
      }
    }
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
      assignedCards: assignedMap,
      mainCard: selectableGroups.any((g) => g.id == 'main')
          ? CardType.fromString(selections['main'])
          : (existing?.mainCard ?? CardType.none),
      card2: selectableGroups.any((g) => g.id == 'card2')
          ? CardType.fromString(selections['card2'])
          : (existing?.card2 ?? CardType.none),
      note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
      clearNote: noteCtrl.text.trim().isEmpty,
      assignedTo: assignedCtrl.text.trim().isEmpty ? null : assignedCtrl.text.trim(),
      clearAssignedTo: assignedCtrl.text.trim().isEmpty,
    );
    await context.read<AppStore>().addOrUpdateGuest(widget.event.id, guest);
  }

  Future<void> _showBulkAssignDialog() async {
    final selectableGroups = widget.event.selectableGroups;
    if (selectableGroups.isEmpty) {
      AppToast.show(
        'Single-card event — every guest gets the card automatically.',
      );
      return;
    }

    // '__keep__' means unchanged, '__none__' means clear selection.
    final choices = <String, String>{
      for (final g in selectableGroups) g.id: '__keep__',
    };

    final apply = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Set Cards (${_selectedIds.length} guests)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: selectableGroups.map((group) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: choices[group.id],
                        isExpanded: true,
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
                        items: [
                          const DropdownMenuItem(
                            value: '__keep__',
                            child: Text('Keep unchanged'),
                          ),
                          const DropdownMenuItem(
                            value: '__none__',
                            child: Text('None'),
                          ),
                          ...group.options.map(
                            (o) => DropdownMenuItem(
                              value: o.id,
                              child: Text(
                                o.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setDialogState(
                          () => choices[group.id] = v ?? '__keep__',
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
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
    final updates = <String, String?>{};
    choices.forEach((groupId, val) {
      if (val == '__keep__') return;
      updates[groupId] = val == '__none__' ? null : val;
    });
    if (updates.isNotEmpty) {
      await context.read<AppStore>().bulkAssignCards(
            eventId: widget.event.id,
            guestIds: _selectedIds,
            groupUpdates: updates,
          );
    }
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _confirmBulkDelete() async {
    final count = _selectedIds.length;
    if (count == 0) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $count ${count == 1 ? 'Guest' : 'Guests'}?'),
        content: Text(
          'Permanently remove $count selected ${count == 1 ? 'guest' : 'guests'} from this prasang?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await context.read<AppStore>().deleteGuests(widget.event.id, _selectedIds);
    if (!mounted) return;
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
    AppToast.show(
      'Deleted $count ${count == 1 ? 'guest' : 'guests'}.',
      isSuccess: true,
    );
  }

  Future<void> _sendInvitation(Guest guest) async {
    if (!widget.event.isActive) {
      AppToast.show(
        'This prasang is closed. Sending is disabled.',
        isError: true,
      );
      return;
    }
    final resolvedCards = guest.resolveCards(widget.event.cardGroups);
    final message = widget.event.messageTemplate
        .replaceAll('{name}', guest.name);
    final store = context.read<AppStore>();

    if (resolvedCards.isEmpty) {
      AppToast.show('Please select a card type for this guest first.', isError: true);
      return;
    }

    // Check all assigned cards upfront so we can show a clear checklist.
    final missingCards = resolvedCards
        .where((item) => !widget.event.assetFor(item.key).isConfigured)
        .toList();
    if (missingCards.isNotEmpty) {
      await _showCardNotReadySheet(
        guest: guest,
        resolvedCards: resolvedCards,
        missingKeys: missingCards.map((e) => e.key).toSet(),
        message: message,
      );
      return;
    }

    try {
      final paths = <String>[];
      for (final item in resolvedCards) {
        final asset = widget.event.assetFor(item.key);
        final resolved = await CardService.ensureLocalFile(
          eventId: widget.event.id,
          asset: asset,
        );
        if (resolved.localPath != asset.localPath) {
          await store.cacheLocalCardAsset(widget.event.id, resolved);
        }
        if (resolved.localPath != null) {
          paths.add(resolved.localPath!);
        }
      }

      if (paths.isNotEmpty) {
        await ShareService.shareToWhatsApp(
          mobile: guest.mobile,
          filePaths: paths,
          message: message,
        );
        await store.toggleFileSent(widget.event.id, guest.id, true);
      } else {
        await ShareService.openWhatsAppChat(
          mobile: guest.mobile,
          message: message,
        );
      }
    } catch (e) {
      if (!mounted) return;
      final cleanError = e.toString().replaceFirst('Exception: ', '');
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.white,
        builder: (ctx) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.inputBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        color: Colors.red.shade700,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Couldn\'t Load Card File',
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Check your internet or re-upload the file',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.softIvory,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.softBorder),
                  ),
                  child: Text(
                    cleanError,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ShareService.openWhatsAppChat(
                            mobile: guest.mobile,
                            message: message,
                          );
                        },
                        icon: const Icon(Icons.chat_rounded, size: 17),
                        label: const Text('Open Chat Only'),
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
  }

  Future<void> _showCardNotReadySheet({
    required Guest guest,
    required List<ResolvedGuestCard> resolvedCards,
    required Set<String> missingKeys,
    required String message,
  }) async {
    final missingCount = missingKeys.length;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.inputBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppTheme.accentGoldSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.accentGold.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.style_outlined,
                      color: Color(0xFF9A6F1C),
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          missingCount == 1
                              ? 'Card Not Uploaded Yet'
                              : '$missingCount Cards Not Uploaded',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Needed before sending to ${guest.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Status Checklist of assigned cards
              ...resolvedCards.map((item) {
                final isMissing = missingKeys.contains(item.key);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isMissing
                          ? const Color(0xFFFFF8EE)
                          : AppTheme.successGreenSoft,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: isMissing
                            ? AppTheme.accentGold.withValues(alpha: 0.35)
                            : AppTheme.successGreen.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isMissing
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_rounded,
                          size: 19,
                          color: isMissing
                              ? const Color(0xFFB45309)
                              : AppTheme.successGreen,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.displayLabel,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isMissing
                                ? Colors.white
                                : AppTheme.successGreen.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isMissing ? 'Missing' : 'Ready',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isMissing
                                  ? const Color(0xFFB45309)
                                  : AppTheme.successGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              // Clear "How to fix" guidance box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.softIvory,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.softBorder),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 17,
                      color: AppTheme.primaryMaroon,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Open the Cards tab, select the missing card, and upload a PDF/image or paste a Google Drive link.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await ShareService.openWhatsAppChat(
                          mobile: guest.mobile,
                          message: message,
                        );
                      },
                      child: const Text('Chat Only'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.onOpenCards?.call();
                      },
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Go to Cards Tab'),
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
      AppToast.show(e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.event.guests;
    final filtered = _filteredGuests;
    final selectableGroups = widget.event.selectableGroups;
    final fileSentCount = all.where((g) => g.fileSent).length;
    final callDoneCount = all.where((g) => g.callDone).length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Slim Collapsible Summary Strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(
                bottom: BorderSide(color: AppTheme.softBorder),
              ),
              boxShadow: AppTheme.softShadow(opacity: 0.03),
            ),
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: selectableGroups.isEmpty
                      ? null
                      : () => setState(
                            () => _showSummaryDetails = !_showSummaryDetails,
                          ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _statTile(
                          label: all.length == 1 ? 'Guest' : 'Guests',
                          value: '${all.length}',
                          color: AppTheme.primaryMaroon,
                          bg: AppTheme.primaryMaroonSoft,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _statTile(
                          label: 'Sent',
                          value: '$fileSentCount/${all.length}',
                          color: AppTheme.successGreen,
                          bg: AppTheme.successGreenSoft,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _statTile(
                          label: 'Called',
                          value: '$callDoneCount/${all.length}',
                          color: AppTheme.infoBlue,
                          bg: AppTheme.infoBlueSoft,
                        ),
                      ),
                      if (selectableGroups.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _showSummaryDetails ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_showSummaryDetails && selectableGroups.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  if (selectableGroups.length == 2 &&
                      selectableGroups.every((g) => g.options.length <= 2))
                    Row(
                      children: [
                        Expanded(
                          child: _groupCountPill(selectableGroups[0], all),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _groupCountPill(selectableGroups[1], all),
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (int i = 0; i < selectableGroups.length; i++) ...[
                          if (i > 0) const SizedBox(height: 6),
                          _groupCountPill(selectableGroups[i], all),
                        ],
                      ],
                    ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),

          // Bulk Action Bar
          if (_selectMode)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryMaroonSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.primaryMaroon.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      setState(() {
                        if (_selectedIds.length == filtered.length &&
                            filtered.isNotEmpty) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds
                            ..clear()
                            ..addAll(filtered.map((g) => g.id));
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _selectedIds.length == filtered.length &&
                                    filtered.isNotEmpty
                                ? Icons.check_box_rounded
                                : _selectedIds.isNotEmpty
                                    ? Icons.indeterminate_check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                            size: 20,
                            color: AppTheme.primaryMaroon,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${_selectedIds.length}/${filtered.length}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryMaroonDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap:
                        _selectedIds.isEmpty ? null : _showBulkAssignDialog,
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: _selectedIds.isEmpty
                            ? Colors.white.withValues(alpha: 0.6)
                            : AppTheme.primaryMaroon,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.style_outlined,
                            size: 15,
                            color: _selectedIds.isEmpty
                                ? AppTheme.textMuted
                                : Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Set Cards',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _selectedIds.isEmpty
                                  ? AppTheme.textMuted
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _selectedIds.isEmpty ? null : _confirmBulkDelete,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _selectedIds.isEmpty
                            ? Colors.white.withValues(alpha: 0.6)
                            : const Color(0xFFFCECEC),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: _selectedIds.isEmpty
                            ? AppTheme.textMuted
                            : Colors.red.shade700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() {
                      _selectMode = false;
                      _selectedIds.clear();
                    }),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.softBorder),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Search + Bulk Select Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search name or mobile...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppTheme.softBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: AppTheme.softBorder),
                        ),
                      ),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                  ),
                ),
                if (!_selectMode) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: _compactView
                        ? 'Detailed View (Card Selectors)'
                        : 'Simple View (Quick Send)',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          setState(() => _compactView = !_compactView),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _compactView
                              ? Colors.white
                              : AppTheme.primaryMaroonSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _compactView
                                ? AppTheme.softBorder
                                : AppTheme.primaryMaroon,
                          ),
                        ),
                        child: Icon(
                          _compactView
                              ? Icons.view_agenda_outlined
                              : Icons.view_list_rounded,
                          size: 21,
                          color: AppTheme.primaryMaroon,
                        ),
                      ),
                    ),
                  ),
                ],
                if (_canEdit && !_selectMode) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Bulk Select & Assign Cards',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _selectMode = true),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.softBorder),
                        ),
                        child: const Icon(
                          Icons.checklist_rounded,
                          size: 21,
                          color: AppTheme.primaryMaroon,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Single Unified Filter Strip (Category picker + Status pills)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _categoryMenuPill(),
                _statusChip('All', _StatusFilter.all),
                _statusChip('Unassigned', _StatusFilter.unassigned),
                _statusChip('File Pending', _StatusFilter.filePending),
                _statusChip('Call Pending', _StatusFilter.callPending),
                _statusChip('Done', _StatusFilter.bothDone),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Guest Cards List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryMaroonSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.people_outline_rounded,
                              color: AppTheme.primaryMaroon,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No matching guests',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Try clearing filters or add a new guest.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          if (all.isEmpty &&
                              _canEdit &&
                              context
                                  .read<AppStore>()
                                  .globalContacts
                                  .isNotEmpty) ...[
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: _pickFromGlobalGuests,
                              icon: const Icon(Icons.contacts_outlined, size: 18),
                              label: Text(
                                'Add from Global Guests (${context.read<AppStore>().globalContacts.length})',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : _compactView
                    ? ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, i) => _buildGuestCard(filtered[i]),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 11),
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
    final bothDone = guest.fileSent && guest.callDone;
    final resolved = guest.resolveCards(widget.event.cardGroups);
    final canSend = resolved.isNotEmpty;
    final initial = guest.name.trim().isNotEmpty
        ? guest.name.trim()[0].toUpperCase()
        : '?';

    final Color avatarBg = bothDone || guest.fileSent
        ? AppTheme.successGreenSoft
        : guest.callDone
            ? AppTheme.infoBlueSoft
            : canSend
                ? AppTheme.primaryMaroonSoft
                : AppTheme.neutralPill;
    final Color avatarFg = bothDone || guest.fileSent
        ? AppTheme.successGreen
        : guest.callDone
            ? AppTheme.infoBlue
            : canSend
                ? AppTheme.primaryMaroon
                : AppTheme.textMuted;

    if (_compactView) {
      return Container(
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryMaroonSoft : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.primaryMaroon : AppTheme.softBorder,
            width: selected ? 1.4 : 1,
          ),
          boxShadow: AppTheme.softShadow(opacity: 0.03),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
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
                : (_canEdit ? () => _openGuestForm(guest) : null),
            child: _compactGuestContent(
              guest: guest,
              store: store,
              initial: initial,
              bothDone: bothDone,
              selected: selected,
              avatarBg: avatarBg,
              avatarFg: avatarFg,
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: selected ? AppTheme.primaryMaroonSoft : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppTheme.primaryMaroon : AppTheme.softBorder,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: AppTheme.softShadow(opacity: 0.055),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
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
              : (_canEdit ? () => _openGuestForm(guest) : null),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Circular status/monogram avatar + Name/Mobile + soft Call icon
                Row(
                  children: [
                    if (_selectMode)
                      SizedBox(
                        width: 38,
                        height: 38,
                        child: Checkbox(
                          value: selected,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selectedIds.add(guest.id);
                            } else {
                              _selectedIds.remove(guest.id);
                            }
                          }),
                        ),
                      )
                    else
                      Container(
                        width: 40,
                        height: 40,
                        margin: const EdgeInsets.only(right: 11),
                        decoration: BoxDecoration(
                          color: avatarBg,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: bothDone
                            ? Icon(
                                Icons.done_all_rounded,
                                size: 19,
                                color: avatarFg,
                              )
                            : guest.fileSent
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 19,
                                    color: avatarFg,
                                  )
                                : Text(
                                    initial,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: avatarFg,
                                    ),
                                  ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            guest.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          GestureDetector(
                            onLongPress: () async {
                              final norm = Guest.normalizeMobile(guest.mobile);
                              await Clipboard.setData(
                                  ClipboardData(text: norm));
                              if (!mounted) return;
                              AppToast.show('Copied $norm');
                            },
                            child: Text(
                              [
                                Guest.formatMobile(guest.mobile),
                                if (guest.category != null &&
                                    guest.category!.isNotEmpty)
                                  guest.category!,
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_selectMode)
                      Tooltip(
                        message: 'Call ${guest.name}',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _callGuest(guest),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppTheme.softIvory,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.call_rounded,
                              size: 17,
                              color: AppTheme.primaryMaroon,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                if (guest.note != null && guest.note!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 51),
                    child: Text(
                      guest.note!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),

                if (widget.event.selectableGroups.isNotEmpty) ...[
                  const SizedBox(height: 11),
                  if (widget.event.selectableGroups.length <= 2)
                    Row(
                      children: [
                        for (int i = 0;
                            i < widget.event.selectableGroups.length;
                            i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _groupSelectorPill(
                              group: widget.event.selectableGroups[i],
                              selectedOptionId: guest.optionIdForGroup(
                                widget.event.selectableGroups[i].id,
                              ),
                              enabled: _canEdit,
                              onChanged: (optId) => store.addOrUpdateGuest(
                                widget.event.id,
                                guest.withGroupOption(
                                  widget.event.selectableGroups[i].id,
                                  optId,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.event.selectableGroups.map((group) {
                        return SizedBox(
                          width: (MediaQuery.of(context).size.width - 62) / 2,
                          child: _groupSelectorPill(
                            group: group,
                            selectedOptionId: guest.optionIdForGroup(group.id),
                            enabled: _canEdit,
                            onChanged: (optId) => store.addOrUpdateGuest(
                              widget.event.id,
                              guest.withGroupOption(group.id, optId),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],

                const SizedBox(height: 11),

                // Row 3: Calm status toggles + solid Send pill
                Row(
                  children: [
                    _statusToggleChip(
                      label: 'Sent',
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
                    const SizedBox(width: 7),
                    _statusToggleChip(
                      label: 'Call',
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
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: widget.event.isActive
                          ? () => _sendInvitation(guest)
                          : null,
                      child: Opacity(
                        opacity: widget.event.isActive ? 1.0 : 0.45,
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          decoration: BoxDecoration(
                            color: canSend
                                ? AppTheme.primaryMaroon
                                : AppTheme.accentGoldSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                canSend
                                    ? Icons.send_rounded
                                    : Icons.style_outlined,
                                size: 14,
                                color: canSend
                                    ? Colors.white
                                    : const Color(0xFF9A6F1C),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                resolved.length >= 2
                                    ? 'Send ${resolved.length}'
                                    : canSend
                                        ? 'Send'
                                        : 'Assign',
                                style: TextStyle(
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w700,
                                  color: canSend
                                      ? Colors.white
                                      : const Color(0xFF9A6F1C),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (guest.sentBy != null || guest.calledBy != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(
                      [
                        if (guest.sentBy != null) 'Sent by ${guest.sentBy}',
                        if (guest.calledBy != null)
                          'Called by ${guest.calledBy}',
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _compactGuestContent({
    required Guest guest,
    required AppStore store,
    required String initial,
    required bool bothDone,
    required bool selected,
    required Color avatarBg,
    required Color avatarFg,
  }) {
    final resolved = guest.resolveCards(widget.event.cardGroups);
    final canSend = resolved.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: [
          if (_selectMode)
            SizedBox(
              width: 32,
              height: 32,
              child: Checkbox(
                value: selected,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selectedIds.add(guest.id);
                  } else {
                    _selectedIds.remove(guest.id);
                  }
                }),
              ),
            )
          else
            Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(right: 11),
              decoration: BoxDecoration(
                color: avatarBg,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: avatarFg,
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  guest.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                GestureDetector(
                  onLongPress: () async {
                    final norm = Guest.normalizeMobile(guest.mobile);
                    await Clipboard.setData(ClipboardData(text: norm));
                    if (!mounted) return;
                    AppToast.show('Copied $norm');
                  },
                  child: Text(
                    [
                      if (guest.mobile.isNotEmpty)
                        Guest.formatMobile(guest.mobile),
                      if (guest.category != null &&
                          guest.category!.isNotEmpty)
                        guest.category!,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
                if (resolved.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 3,
                    children: resolved.map((r) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: r.option.color.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 5.5,
                              height: 5.5,
                              decoration: BoxDecoration(
                                color: r.option.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              () {
                                if (r.group.isSingleCard) return r.group.name;
                                final opt = r.option.displayShort;
                                final grp = r.group.name;
                                final firstWord = grp.split(' ').first.toLowerCase();
                                if (opt.toLowerCase().contains(firstWord) ||
                                    opt.toLowerCase().startsWith(
                                      firstWord.isNotEmpty ? '${firstWord[0]} ' : '',
                                    )) {
                                  return opt;
                                }
                                final shortGrp = grp.split(' ').first;
                                return '$shortGrp: $opt';
                              }(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: r.option.color,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          if (!_selectMode) ...[
            const SizedBox(width: 8),
            if (canSend && guest.fileSent && widget.event.isActive)
              PopupMenuButton<String>(
                tooltip: 'Sent options',
                offset: const Offset(0, 6),
                onSelected: (v) async {
                  if (v == 'resend') {
                    await _sendInvitation(guest);
                  } else if (v == 'uncheck') {
                    await store.toggleFileSent(
                      widget.event.id,
                      guest.id,
                      false,
                    );
                    AppToast.show('Marked ${guest.name} as pending');
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'resend',
                    height: 40,
                    child: Row(
                      children: [
                        Icon(
                          Icons.send_rounded,
                          size: 17,
                          color: AppTheme.primaryMaroon,
                        ),
                        SizedBox(width: 10),
                        Text('Resend on WhatsApp'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'uncheck',
                    height: 40,
                    child: Row(
                      children: [
                        Icon(
                          Icons.undo_rounded,
                          size: 17,
                          color: AppTheme.textPrimary,
                        ),
                        SizedBox(width: 10),
                        Text('Uncheck Sent (Send Later)'),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppTheme.successGreenSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    bothDone ? Icons.done_all_rounded : Icons.check_rounded,
                    size: 18,
                    color: AppTheme.successGreen,
                  ),
                ),
              )
            else
              Tooltip(
                message: !widget.event.isActive
                    ? 'Prasang is closed'
                    : (canSend ? 'Send on WhatsApp' : 'Assign Card'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: !widget.event.isActive
                      ? () => AppToast.show(
                            'This prasang is closed. Sending is disabled.',
                            isError: true,
                          )
                      : (canSend
                          ? () => _sendInvitation(guest)
                          : (_canEdit
                              ? () => _openGuestForm(guest)
                              : () => _sendInvitation(guest))),
                  child: Opacity(
                    opacity: widget.event.isActive ? 1.0 : 0.45,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: canSend
                            ? AppTheme.primaryMaroon
                            : AppTheme.softIvory,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        canSend ? Icons.send_rounded : Icons.style_outlined,
                        size: 17,
                        color:
                            canSend ? Colors.white : AppTheme.primaryMaroon,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _groupSelectorPill({
    required CardGroupConfig group,
    required String? selectedOptionId,
    required bool enabled,
    required ValueChanged<String?> onChanged,
  }) {
    final selectedOpt = group.optionById(selectedOptionId);
    final isNone = selectedOpt == null;
    final accent = selectedOpt?.color ?? AppTheme.textMuted;

    final chip = Container(
      padding: const EdgeInsets.fromLTRB(11, 7, 8, 7),
      decoration: BoxDecoration(
        color: isNone ? AppTheme.softIvory : accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  group.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 8.8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.45,
                    color: AppTheme.textMuted,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (!isNone) ...[
                      Container(
                        width: 6.5,
                        height: 6.5,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        selectedOpt?.displayShort ?? 'None',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight: isNone ? FontWeight.w500 : FontWeight.w700,
                          color:
                              isNone ? AppTheme.textMuted : AppTheme.textPrimary,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (enabled)
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: AppTheme.textMuted,
            ),
        ],
      ),
    );

    if (!enabled) return chip;

    return PopupMenuButton<String>(
      tooltip: 'Set ${group.name}',
      initialValue: selectedOptionId ?? '__none__',
      onSelected: (v) => onChanged(v == '__none__' ? null : v),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      offset: const Offset(0, 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.softBorder),
      ),
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: '__none__',
          height: 40,
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppTheme.inputBorder,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'None',
                  style: TextStyle(
                    color: isNone ? AppTheme.primaryMaroon : AppTheme.textPrimary,
                    fontWeight: isNone ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (isNone)
                const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: AppTheme.primaryMaroon,
                ),
            ],
          ),
        ),
        ...group.options.map((opt) {
          final isSelected = selectedOptionId == opt.id;
          return PopupMenuItem<String>(
            value: opt.id,
            height: 42,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: opt.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    opt.label,
                    style: TextStyle(
                      color: isSelected
                          ? AppTheme.primaryMaroon
                          : AppTheme.textPrimary,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (isSelected)
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppTheme.primaryMaroon,
                  ),
              ],
            ),
          );
        }),
      ],
      child: chip,
    );
  }

  Widget _dynamicOptionSegmented({
    required CardGroupConfig group,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    final items = <({String? id, String label, Color color, bool isNone})>[
      (id: null, label: 'None', color: AppTheme.textPrimary, isNone: true),
      ...group.options.map(
        (o) => (id: o.id, label: o.displayShort, color: o.color, isNone: false),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.neutralPill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: items.map((item) {
          final selected = value == item.id;
          final bg = !selected
              ? Colors.transparent
              : item.isNone
                  ? Colors.white
                  : AppTheme.primaryMaroon;
          final fg = !selected
              ? AppTheme.textMuted
              : item.isNone
                  ? AppTheme.textPrimary
                  : Colors.white;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () => onChanged(item.id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 5.5, horizontal: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(7),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: item.isNone ? 0.06 : 0.16,
                            ),
                            blurRadius: 4,
                            offset: const Offset(0, 1.5),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.8,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _statTile({
    required String label,
    required String value,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupCountPill(CardGroupConfig group, List<Guest> all) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.softIvory,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.softBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            group.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              for (final opt in group.options)
                _miniDotCount(
                  opt.color,
                  '${opt.displayShort} ${all.where((g) => g.optionIdForGroup(group.id) == opt.id).length}',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniDotCount(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: checked
              ? activeColor.withValues(alpha: 0.12)
              : AppTheme.softIvory,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              checked ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              size: 15,
              color: checked ? activeColor : AppTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: checked ? activeColor : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryMenuPill() {
    final active = _selectedCategory != null;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PopupMenuButton<String>(
        tooltip: 'Filter by Category',
        initialValue: _selectedCategory ?? '__all__',
        onSelected: (v) => setState(
          () => _selectedCategory = v == '__all__' ? null : v,
        ),
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        offset: const Offset(0, 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppTheme.softBorder),
        ),
        itemBuilder: (_) => [
          PopupMenuItem<String>(
            value: '__all__',
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'All Categories',
                    style: TextStyle(
                      color: _selectedCategory == null
                          ? AppTheme.primaryMaroon
                          : AppTheme.textPrimary,
                      fontWeight: _selectedCategory == null
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                if (_selectedCategory == null)
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppTheme.primaryMaroon,
                  ),
              ],
            ),
          ),
          ...GuestCategories.presets.map(
            (c) {
              final isSelected = _selectedCategory == c;
              return PopupMenuItem<String>(
                value: c,
                height: 40,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        c,
                        style: TextStyle(
                          color: isSelected
                              ? AppTheme.primaryMaroon
                              : AppTheme.textPrimary,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: AppTheme.primaryMaroon,
                      ),
                  ],
                ),
              );
            },
          ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: active ? AppTheme.primaryMaroonSoft : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? AppTheme.primaryMaroon : AppTheme.softBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_list_rounded,
                size: 14,
                color: active ? AppTheme.primaryMaroon : AppTheme.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                _selectedCategory ?? 'Category',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active ? AppTheme.primaryMaroon : AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: active ? AppTheme.primaryMaroon : AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(String label, _StatusFilter filter) {
    final selected = _statusFilter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _statusFilter = filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryMaroon : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppTheme.primaryMaroon : AppTheme.softBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppTheme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Allows typing up to 10 digits OR pasting numbers in any Indian format
/// (`+91 98765 43210`, `0091-...`, `09876543210`, Gujarati digits, etc.).
class _IndianMobileFormatter extends TextInputFormatter {
  const _IndianMobileFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    if (raw.isEmpty) return newValue;

    final normalized = Guest.normalizeMobile(raw);
    final clamped = normalized.length > 10
        ? normalized.substring(0, 10)
        : normalized;

    final offset = clamped == raw
        ? newValue.selection.baseOffset.clamp(0, clamped.length)
        : clamped.length;

    return TextEditingValue(
      text: clamped,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
