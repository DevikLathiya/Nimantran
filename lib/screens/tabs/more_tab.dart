import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/excel_service.dart';
import '../../services/share_service.dart';
import '../../state/app_store.dart';
import '../../theme/app_theme.dart';

class MoreTab extends StatelessWidget {
  final PrasangEvent event;
  final EventMember member;

  const MoreTab({
    super.key,
    required this.event,
    required this.member,
  });

  Future<void> _exportContacts(BuildContext context) async {
    try {
      final file = await ExcelService.exportContactsOnly(
        eventName: event.name,
        guests: event.guests,
      );
      await ShareService.shareExcelFile(
        file,
        '${event.name} — Contact List (Name & Mobile)',
      );
    } catch (e) {
      if (!context.mounted) return;
      _showMsg(context, 'Export failed: $e', isError: true);
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    try {
      final file = await ExcelService.exportFullBackup(
        eventName: event.name,
        guests: event.guests,
      );
      await ShareService.shareExcelFile(
        file,
        '${event.name} — Full Backup Excel',
      );
    } catch (e) {
      if (!context.mounted) return;
      _showMsg(context, 'Backup failed: $e', isError: true);
    }
  }

  Future<void> _importExcel(BuildContext context) async {
    try {
      final parsed = await ExcelService.pickAndParseExcel();
      if (parsed == null || !context.mounted) return;
      if (parsed.isEmpty) {
        _showMsg(context, 'No valid rows found in Excel file.', isError: true);
        return;
      }

      // Let user search and choose which contacts to import (great for relatives!)
      final chosen = await showModalBottomSheet<List<Guest>>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => _ImportPickerSheet(guests: parsed),
      );
      if (chosen == null || chosen.isEmpty || !context.mounted) return;

      final added = await context.read<AppStore>().importGuests(event.id, chosen);
      if (!context.mounted) return;
      final skipped = chosen.length - added;
      _showMsg(
        context,
        'Imported $added new guest(s)${skipped > 0 ? ' ($skipped duplicate(s) skipped)' : ''}.',
      );
    } catch (e) {
      if (!context.mounted) return;
      _showMsg(context, 'Import failed: $e', isError: true);
    }
  }

  Future<void> _editCloudinary(BuildContext context) async {
    final store = context.read<AppStore>();
    final cloudCtrl = TextEditingController(text: store.cloudinaryCloudName);
    final presetCtrl = TextEditingController(text: store.cloudinaryUploadPreset);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cloudinary Settings (Optional)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your free Cloudinary Cloud Name & Unsigned Upload Preset to upload cards (≤10 MB) directly from the app.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cloudCtrl,
              decoration: const InputDecoration(labelText: 'Cloud Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: presetCtrl,
              decoration: const InputDecoration(labelText: 'Unsigned Upload Preset'),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await store.saveCloudinarySettings(
        cloudName: cloudCtrl.text,
        uploadPreset: presetCtrl.text,
      );
      if (!context.mounted) return;
      _showMsg(context, 'Cloudinary settings saved.');
    }
  }

  void _showMsg(BuildContext context, String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : AppTheme.successGreen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final canImportExport = member.role.canImportExport;
    final isAdmin = member.role.canManageTeam;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text(
          'Excel Import / Export',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.share_outlined, color: AppTheme.primaryMaroon),
                title: const Text('Share Contacts (.xlsx)'),
                subtitle: const Text('Exports ONLY Name & Mobile for relatives'),
                trailing: const Icon(Icons.chevron_right),
                onTap: canImportExport ? () => _exportContacts(context) : null,
              ),
              const Divider(height: 1, color: AppTheme.softBorder),
              ListTile(
                leading: const Icon(Icons.backup_outlined, color: AppTheme.infoBlue),
                title: const Text('Full Backup (.xlsx)'),
                subtitle: const Text(
                  'All columns: Category, Cards, File Sent, Call Done, Note',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: canImportExport ? () => _exportBackup(context) : null,
              ),
              const Divider(height: 1, color: AppTheme.softBorder),
              ListTile(
                leading:
                    const Icon(Icons.upload_file_outlined, color: AppTheme.successGreen),
                title: const Text('Import Excel (.xlsx)'),
                subtitle: const Text(
                  'Supports 2-column (Name, Mobile) or full backup with picker',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: canImportExport && event.isActive
                    ? () => _importExcel(context)
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Prasang & Cloud Settings',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.cloud_outlined, color: AppTheme.accentGold),
                title: const Text('Cloudinary Settings'),
                subtitle: Text(
                  context.watch<AppStore>().cloudinaryCloudName.isEmpty
                      ? 'Not configured (Drive links & Offline pick always work)'
                      : 'Cloud: ${context.watch<AppStore>().cloudinaryCloudName}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _editCloudinary(context),
              ),
              if (isAdmin) ...[
                const Divider(height: 1, color: AppTheme.softBorder),
                SwitchListTile(
                  secondary: Icon(
                    event.isActive ? Icons.event_available : Icons.event_busy,
                    color: event.isActive ? AppTheme.successGreen : Colors.grey,
                  ),
                  title: const Text('Prasang Active'),
                  subtitle: Text(
                    event.isActive
                        ? 'Team can edit and update statuses'
                        : 'Event is closed / read-only',
                  ),
                  value: event.isActive,
                  activeThumbColor: AppTheme.successGreen,
                  onChanged: (v) => store.setEventActive(event.id, v),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ImportPickerSheet extends StatefulWidget {
  final List<Guest> guests;

  const _ImportPickerSheet({required this.guests});

  @override
  State<_ImportPickerSheet> createState() => _ImportPickerSheetState();
}

class _ImportPickerSheetState extends State<_ImportPickerSheet> {
  String _query = '';
  late final Set<int> _selected = {for (int i = 0; i < widget.guests.length; i++) i};

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final visible = <MapEntry<int, Guest>>[];
    for (int i = 0; i < widget.guests.length; i++) {
      final g = widget.guests[i];
      if (q.isEmpty ||
          g.name.toLowerCase().contains(q) ||
          g.mobile.contains(q)) {
        visible.add(MapEntry(i, g));
      }
    }

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Select Guests (${_selected.length}/${widget.guests.length})',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selected.length == widget.guests.length) {
                        _selected.clear();
                      } else {
                        _selected.addAll(
                          List.generate(widget.guests.length, (i) => i),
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
                hintText: 'Search imported contacts...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: visible.length,
              itemBuilder: (_, i) {
                final entry = visible[i];
                final checked = _selected.contains(entry.key);
                return CheckboxListTile(
                  value: checked,
                  title: Text(entry.value.name),
                  subtitle: Text(entry.value.mobile),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _selected.add(entry.key);
                    } else {
                      _selected.remove(entry.key);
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
                onPressed: _selected.isEmpty
                    ? null
                    : () {
                        final list = _selected
                            .map((i) => widget.guests[i])
                            .toList();
                        Navigator.pop(context, list);
                      },
                icon: const Icon(Icons.download_done_rounded),
                label: Text('Import ${_selected.length} Guest(s)'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
