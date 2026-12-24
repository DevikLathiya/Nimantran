import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/excel_service.dart';
import '../services/gujarati_search.dart';
import '../services/toast_service.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';

class GlobalGuestsTab extends StatefulWidget {
  const GlobalGuestsTab({super.key});

  @override
  State<GlobalGuestsTab> createState() => GlobalGuestsTabState();
}

class GlobalGuestsTabState extends State<GlobalGuestsTab> {
  static const _uuid = Uuid();
  String _search = '';
  String? _selectedCategory;
  bool _selectMode = false;
  final Set<String> _selectedIds = {};

  void openAddContact() => _openContactForm();

  Future<void> importFromExcel() => _importExcel();

  List<GlobalContact> _filtered(List<GlobalContact> all) {
    final q = _search.trim().toLowerCase();
    return all.where((c) {
      if (_selectedCategory != null && c.category != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        return GujaratiSearch.matchesAny([c.name, c.mobile, c.category, c.note], q);
      }
      return true;
    }).toList();
  }

  Future<void> _openContactForm([GlobalContact? existing]) async {
    final store = context.read<AppStore>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final mobileCtrl = TextEditingController(text: existing?.mobile ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    String? category = existing?.category;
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
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
                  const SizedBox(height: 12),
                  Text(
                    existing == null ? 'Add Global Guest' : 'Edit Global Guest',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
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
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number *',
                      hintText: '9876543210',
                      prefixIcon: Icon(Icons.phone_outlined),
                      prefixText: '+91 ',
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
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Note (Optional)',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      formError!,
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (existing != null)
                        TextButton.icon(
                          onPressed: () async {
                            await store.deleteGlobalContact(existing.id);
                            if (ctx.mounted) Navigator.pop(ctx, false);
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.red.shade700,
                            size: 19,
                          ),
                          label: Text(
                            'Delete',
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                      const Spacer(),
                      OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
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
                          final mobileErr = Guest.validateMobile(mobileCtrl.text);
                          if (mobileErr != null) {
                            setModalState(() => formError = mobileErr);
                            return;
                          }
                          final normMobile = Guest.normalizeMobile(mobileCtrl.text);
                          final dup = store.globalContacts.where((c) {
                            if (c.id == existing?.id) return false;
                            return Guest.normalizeMobile(c.mobile) == normMobile;
                          }).firstOrNull;
                          if (dup != null) {
                            setModalState(
                              () => formError =
                                  'Number already exists for ${dup.name}.',
                            );
                            return;
                          }
                          Navigator.pop(ctx, true);
                        },
                        child: Text(existing == null ? 'Save' : 'Update'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final contact = (existing ??
            GlobalContact(id: _uuid.v4(), name: '', mobile: ''))
        .copyWith(
      name: nameCtrl.text.trim(),
      mobile: Guest.normalizeMobile(mobileCtrl.text.trim()),
      category: category,
      clearCategory: category == null,
      note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
      clearNote: noteCtrl.text.trim().isEmpty,
    );
    await store.addOrUpdateGlobalContact(contact);
    AppToast.show(
      existing == null ? 'Added to Global Guests' : 'Contact updated',
      isSuccess: true,
    );
  }

  Future<void> _importExcel() async {
    BuildContext? loaderCtx;
    void closeLoader() {
      final ctx = loaderCtx;
      loaderCtx = null;
      if (ctx != null && ctx.mounted) Navigator.of(ctx).pop();
    }

    try {
      final sheets = await ExcelService.pickAndParseExcelSheets(
        onFilePicked: () {
          if (!mounted) return;
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dCtx) {
              loaderCtx = dCtx;
              return const PopScope(
                canPop: false,
                child: AlertDialog(
                  content: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.6),
                      ),
                      SizedBox(width: 16),
                      Expanded(child: Text('Reading Excel file...')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
      closeLoader();
      if (sheets == null || !mounted) return;
      if (sheets.isEmpty) {
        AppToast.show('No valid rows found in Excel file.', isError: true);
        return;
      }

      List<Guest>? parsed;
      if (sheets.length == 1) {
        parsed = sheets.first.guests;
      } else {
        parsed = await showModalBottomSheet<List<Guest>>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select Sheet to Import',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: sheets.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final s = sheets[i];
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppTheme.softBorder),
                          ),
                          tileColor: AppTheme.softIvory,
                          leading: const Icon(
                            Icons.table_chart_outlined,
                            color: AppTheme.primaryMaroon,
                          ),
                          title: Text(
                            s.sheetName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${s.guests.length} rows found'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.pop(ctx, s.guests),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      if (parsed == null || parsed.isEmpty || !mounted) return;

      final added = await context.read<AppStore>().importGlobalContacts(parsed);
      if (!mounted) return;
      final skipped = parsed.length - added;
      AppToast.show(
        'Saved $added new contact(s)${skipped > 0 ? ' ($skipped duplicate(s) skipped)' : ''}.',
        isSuccess: true,
      );
    } catch (e) {
      closeLoader();
      if (!mounted) return;
      AppToast.show('Import failed: $e', isError: true);
    }
  }

  Future<void> _confirmBulkDelete() async {
    final count = _selectedIds.length;
    if (count == 0) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $count Contact(s)?'),
        content: Text('Remove $count selected contact(s) from Global Guests?'),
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
    if (ok != true || !mounted) return;
    await context.read<AppStore>().deleteGlobalContacts(_selectedIds);
    if (!mounted) return;
    setState(() {
      _selectMode = false;
      _selectedIds.clear();
    });
    AppToast.show('Deleted $count contact(s).', isSuccess: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    // Merge saved global contacts with guests from all prasangs (no duplicates).
    final seenMobiles = <String>{};
    final seenNames = <String>{};
    final all = <GlobalContact>[];
    for (final c in store.globalContacts) {
      final norm = Guest.normalizeMobile(c.mobile);
      final normName = c.name.trim().toLowerCase();
      if (norm.isNotEmpty) {
        if (!seenMobiles.add(norm)) continue;
      } else if (normName.isNotEmpty) {
        if (!seenNames.add(normName)) continue;
      }
      all.add(c);
    }
    for (final event in store.events) {
      for (final g in event.guests) {
        final norm = Guest.normalizeMobile(g.mobile);
        final normName = g.name.trim().toLowerCase();
        if (norm.isNotEmpty) {
          if (!seenMobiles.add(norm)) continue;
        } else if (normName.isNotEmpty) {
          if (!seenNames.add(normName)) continue;
        }
        all.add(
          GlobalContact(
            id: g.id,
            name: g.name,
            mobile: norm.isEmpty ? g.mobile : norm,
            category: g.category,
            note: g.note,
            sortOrder: g.sortOrder,
          ),
        );
      }
    }
    final filtered = _filtered(all);

    return Column(
      children: [
        if (_selectMode)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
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
                          ..addAll(filtered.map((c) => c.id));
                      }
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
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
                    child: const Icon(Icons.close_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search ${all.length} contacts...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppTheme.softBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppTheme.primaryMaroon,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Filter by Category',
                initialValue: _selectedCategory ?? '__all__',
                offset: const Offset(0, 6),
                onSelected: (v) => setState(
                  () => _selectedCategory = v == '__all__' ? null : v,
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
                  ...GuestCategories.presets.map((c) {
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
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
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
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _selectedCategory != null
                        ? AppTheme.primaryMaroonSoft
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedCategory != null
                          ? AppTheme.primaryMaroon
                          : AppTheme.softBorder,
                    ),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 20,
                    color: _selectedCategory != null
                        ? AppTheme.primaryMaroon
                        : AppTheme.textMuted,
                  ),
                ),
              ),
              if (!_selectMode && all.isNotEmpty) ...[
                const SizedBox(width: 8),
                InkWell(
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
                      size: 20,
                      color: AppTheme.primaryMaroon,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: const BoxDecoration(
                            color: AppTheme.primaryMaroonSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.contacts_outlined,
                            size: 28,
                            color: AppTheme.primaryMaroon,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          all.isEmpty
                              ? 'No Global Guests Yet'
                              : 'No matching contacts',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          all.isEmpty
                              ? 'Add contacts once or import from Excel—use them across any Prasang.'
                              : 'Try clearing your search or category filter.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        if (all.isEmpty) ...[
                          const SizedBox(height: 16),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _importExcel,
                                icon: const Icon(Icons.upload_file_outlined, size: 18),
                                label: const Text('Import Excel'),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton.icon(
                                onPressed: () => _openContactForm(),
                                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                                label: const Text('Add Guest'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final c = filtered[i];
                    final selected = _selectedIds.contains(c.id);
                    final initial = c.name.trim().isNotEmpty
                        ? c.name.trim()[0].toUpperCase()
                        : '?';
                    return Container(
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primaryMaroonSoft
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? AppTheme.primaryMaroon
                              : AppTheme.softBorder,
                          width: selected ? 1.4 : 1,
                        ),
                        boxShadow: AppTheme.softShadow(opacity: 0.04),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onLongPress: () {
                            if (!_selectMode) {
                              setState(() {
                                _selectMode = true;
                                _selectedIds.add(c.id);
                              });
                            }
                          },
                          onTap: _selectMode
                              ? () => setState(() {
                                    if (selected) {
                                      _selectedIds.remove(c.id);
                                    } else {
                                      _selectedIds.add(c.id);
                                    }
                                  })
                              : () => _openContactForm(c),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 11,
                            ),
                            child: Row(
                            children: [
                              if (_selectMode)
                                SizedBox(
                                  width: 32,
                                  height: 32,
                                  child: Checkbox(
                                    value: selected,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        _selectedIds.add(c.id);
                                      } else {
                                        _selectedIds.remove(c.id);
                                      }
                                    }),
                                  ),
                                )
                              else
                                Container(
                                  width: 34,
                                  height: 34,
                                  margin: const EdgeInsets.only(right: 10),
                                  decoration: const BoxDecoration(
                                    color: AppTheme.primaryMaroonSoft,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryMaroon,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      [
                                        if (c.mobile.isNotEmpty)
                                          Guest.formatMobile(c.mobile),
                                        if (c.category != null &&
                                            c.category!.isNotEmpty)
                                          c.category!,
                                      ].join(' • '),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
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
                    );
                  },
                ),
        ),
      ],
    );
  }
}
