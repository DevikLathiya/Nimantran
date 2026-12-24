import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/excel_service.dart';
import '../../services/gujarati_search.dart';
import '../../services/share_service.dart';
import '../../services/toast_service.dart';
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
    if (event.guests.isEmpty) {
      _showMsg(context, 'No guests to export yet.', isError: true);
      return;
    }

    final result = await showModalBottomSheet<({List<Guest> guests, String label})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => _ShareContactsSheet(guests: event.guests),
    );
    if (result == null || result.guests.isEmpty || !context.mounted) return;

    try {
      final exportName = result.label.isNotEmpty
          ? '${event.name} (${result.label})'
          : event.name;
      final file = await ExcelService.exportContactsOnly(
        eventName: exportName,
        guests: result.guests,
      );
      await ShareService.shareExcelFile(
        file,
        result.label.isNotEmpty
            ? '${event.name} — ${result.label} (${result.guests.length} Contacts)'
            : '${event.name} — Contact List (${result.guests.length} Contacts)',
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
        cardGroups: event.cardGroups,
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

  Future<void> _showImportFormatGuide(BuildContext context) async {
    final groupNames = event.cardGroups
        .where((g) => !g.isSingleCard)
        .map((g) => g.name)
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppTheme.successGreenSoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.table_chart_outlined,
                      color: AppTheme.successGreen,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Excel Format Guide',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Supported .xlsx columns & sample layout',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'SAMPLE TABLE (.xlsx)',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              // Visual Sample Excel Table
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.softBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    // Header row
                    Container(
                      color: AppTheme.primaryMaroonSoft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: const Row(
                        children: [
                          _SampleCell('Name *', flex: 3, isHeader: true),
                          _SampleCell('Mobile *', flex: 3, isHeader: true),
                          _SampleCell('Category', flex: 2, isHeader: true),
                          _SampleCell('Note', flex: 2, isHeader: true),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          _SampleCell('Rahul Patel', flex: 3),
                          _SampleCell('9876543210', flex: 3),
                          _SampleCell('Parivar', flex: 2),
                          _SampleCell('VIP', flex: 2),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          _SampleCell('અંકુર પટેલ', flex: 3),
                          _SampleCell('+91 91234...', flex: 3),
                          _SampleCell('Mosal', flex: 2),
                          _SampleCell('—', flex: 2),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Optional Columns Pills
              const Text(
                'OPTIONAL COLUMNS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...['Category', 'Note', 'Sent', 'Call', ...groupNames].map(
                    (col) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.softIvory,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.softBorder),
                      ),
                      child: Text(
                        col,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Compact Tips Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.softIvory,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.softBorder),
                ),
                child: const Column(
                  children: [
                    _FormatTipRow(
                      text:
                          'Only Name and Mobile are required. Extra columns are optional.',
                    ),
                    SizedBox(height: 7),
                    _FormatTipRow(
                      text:
                          'Mobile accepts 10 digits, +91, leading 0, spaces, or Gujarati digits.',
                    ),
                    SizedBox(height: 7),
                    _FormatTipRow(
                      text:
                          'Multi-sheet .xlsx files work — you can pick which sheet to import.',
                    ),
                  ],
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
                      onPressed: event.isActive &&
                              (member.role.canImportExport ||
                                  context.read<AppStore>().isAppOwner)
                          ? () {
                              Navigator.pop(ctx);
                              _importExcel(context);
                            }
                          : null,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Choose Excel File'),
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

  Future<void> _importExcel(BuildContext context) async {
    BuildContext? loaderCtx;
    void closeLoader() {
      final ctx = loaderCtx;
      loaderCtx = null;
      if (ctx != null && ctx.mounted) {
        Navigator.of(ctx).pop();
      }
    }

    try {
      final sheets = await ExcelService.pickAndParseExcelSheets(
        cardGroups: event.cardGroups,
        onFilePicked: () {
          if (!context.mounted) return;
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
                      Expanded(
                        child: Text('Reading Excel file...'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
      closeLoader();
      if (sheets == null || !context.mounted) return;
      if (sheets.isEmpty) {
        _showMsg(context, 'No valid rows found in Excel file.', isError: true);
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
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'This Excel file has multiple tabs. Choose one:',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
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
      if (parsed == null || parsed.isEmpty || !context.mounted) return;

      // Let user search and choose which contacts to import (great for relatives!)
      final chosen = await showModalBottomSheet<List<Guest>>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => _ImportPickerSheet(guests: parsed!),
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
      closeLoader();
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

  Future<void> _deletePrasang(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Prasang?'),
        content: Text(
          'Permanently delete "${event.name}" and all its guests and team members? This cannot be undone.',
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
    if (confirm != true || !context.mounted) return;
    try {
      await context.read<AppStore>().deleteEvent(event.id);
      if (!context.mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!context.mounted) return;
      _showMsg(context, 'Could not delete prasang: $e', isError: true);
    }
  }

  void _showMsg(BuildContext context, String msg, {bool isError = false}) {
    AppToast.show(msg, isError: isError, isSuccess: !isError);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final canImportExport = member.role.canImportExport;
    final isAdmin = member.role.canManageTeam;
    final isSuperAdmin = context.watch<AppStore>().isAppOwner;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        if (!canImportExport) ...[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppTheme.primaryMaroonSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.primaryMaroon.withValues(alpha: 0.16),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: AppTheme.primaryMaroon,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Excel import & export is only available for Admin or Manager.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.primaryMaroonDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        Opacity(
          opacity: canImportExport ? 1.0 : 0.55,
          child: Column(
            children: [
              // Bold Emerald Hero Import Banner
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0A4A45),
                      Color(0xFF0F766E),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppTheme.softShadow(
                    color: const Color(0xFF0F766E),
                    opacity: 0.24,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.upload_file_rounded,
                            color: Colors.white,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Import Excel (.xlsx)',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Bulk add guests from multi-sheet files',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _showImportFormatGuide(context),
                              child: const SizedBox(
                                height: 42,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.help_outline_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Format Guide',
                                      style: TextStyle(
                                        fontSize: 12.8,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: !canImportExport
                                  ? () => AppToast.show(
                                        'Only Admin or Manager can import Excel.',
                                        isError: true,
                                      )
                                  : (event.isActive
                                      ? () => _importExcel(context)
                                      : null),
                              child: const SizedBox(
                                height: 42,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.folder_open_rounded,
                                      size: 16,
                                      color: Color(0xFF0A4A45),
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Choose File',
                                      style: TextStyle(
                                        fontSize: 12.8,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0A4A45),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Compact 2-Column Export Actions
              Row(
                children: [
                  Expanded(
                    child: _exportTile(
                      icon: Icons.share_outlined,
                      color: AppTheme.primaryMaroon,
                      bg: AppTheme.primaryMaroonSoft,
                      title: 'Share Contacts',
                      subtitle: 'Name & Mobile',
                      onTap: !canImportExport
                          ? () => AppToast.show(
                                'Only Admin or Manager can export Excel.',
                                isError: true,
                              )
                          : () => _exportContacts(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _exportTile(
                      icon: Icons.backup_outlined,
                      color: AppTheme.infoBlue,
                      bg: AppTheme.infoBlueSoft,
                      title: 'Full Backup',
                      subtitle: 'All columns (.xlsx)',
                      onTap: !canImportExport
                          ? () => AppToast.show(
                                'Only Admin or Manager can export Excel.',
                                isError: true,
                              )
                          : () => _exportBackup(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (isSuperAdmin || isAdmin) ...[
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              'PRASANG SETTINGS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: AppTheme.textMuted,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.softBorder, width: 1.1),
              boxShadow: AppTheme.softShadow(opacity: 0.045),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: Column(
              children: [
                if (isSuperAdmin) ...[
                  ListTile(
                    dense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    leading: _tileIcon(
                      Icons.cloud_outlined,
                      AppTheme.accentGold,
                      AppTheme.accentGoldSoft,
                    ),
                    title: const Text(
                      'Cloudinary Settings',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    subtitle: Text(
                      context.watch<AppStore>().cloudinaryCloudName.isEmpty
                          ? 'Optional (Drive & Offline always work)'
                          : 'Cloud: ${context.watch<AppStore>().cloudinaryCloudName}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textMuted,
                    ),
                    onTap: () => _editCloudinary(context),
                  ),
                  if (isAdmin)
                    const Divider(height: 1, color: AppTheme.softBorder),
                ],
                if (isAdmin) ...[
                  SwitchListTile(
                    dense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    secondary: _tileIcon(
                      event.isActive ? Icons.event_available : Icons.event_busy,
                      event.isActive ? AppTheme.successGreen : AppTheme.textMuted,
                      event.isActive
                          ? AppTheme.successGreenSoft
                          : AppTheme.neutralPill,
                    ),
                    title: const Text(
                      'Prasang Active',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    subtitle: Text(
                      event.isActive
                          ? 'Team can edit & send'
                          : 'Event is closed (read-only)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    value: event.isActive,
                    activeThumbColor: AppTheme.successGreen,
                    onChanged: (v) => store.setEventActive(event.id, v),
                  ),
                  const Divider(height: 1, color: AppTheme.softBorder),
                  ListTile(
                    dense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    leading: _tileIcon(
                      Icons.delete_outline_rounded,
                      Colors.red.shade700,
                      const Color(0xFFFCECEC),
                    ),
                    title: Text(
                      'Delete Prasang',
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: const Text(
                      'Permanently remove event & guests',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    onTap: () => _deletePrasang(context),
                  ),
                ],
              ],
            ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _exportTile({
    required IconData icon,
    required Color color,
    required Color bg,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.softBorder, width: 1.1),
        boxShadow: AppTheme.softShadow(opacity: 0.05),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _tileIcon(icon, color, bg, size: 38),
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 16,
                      color: AppTheme.textMuted.withValues(alpha: 0.65),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.2,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tileIcon(
    IconData icon,
    Color color,
    Color bg, {
    double size = 36,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: size * 0.52, color: color),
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
          GujaratiSearch.matchesAny([g.name, g.mobile], q)) {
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

class _SampleCell extends StatelessWidget {
  final String text;
  final int flex;
  final bool isHeader;

  const _SampleCell(
    this.text, {
    this.flex = 1,
    this.isHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: isHeader ? 11 : 11.2,
          fontWeight: isHeader ? FontWeight.w700 : FontWeight.w500,
          color: isHeader ? AppTheme.primaryMaroonDark : AppTheme.textPrimary,
        ),
      ),
    );
  }
}

class _FormatTipRow extends StatelessWidget {
  final String text;

  const _FormatTipRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.check_circle_outline_rounded,
            size: 14,
            color: AppTheme.successGreen,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11.8,
              height: 1.35,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareContactsSheet extends StatefulWidget {
  final List<Guest> guests;

  const _ShareContactsSheet({required this.guests});

  @override
  State<_ShareContactsSheet> createState() => _ShareContactsSheetState();
}

class _ShareContactsSheetState extends State<_ShareContactsSheet> {
  // 0 = By Category, 1 = Pick Guests
  int _mode = 0;
  final Set<String> _selectedCategories = {};
  final Set<String> _selectedGuestIds = {};
  String _search = '';

  late final List<String> _categories;
  late final bool _hasUncategorized;

  @override
  void initState() {
    super.initState();
    final cats = <String>{};
    bool hasEmpty = false;
    for (final g in widget.guests) {
      final c = g.category?.trim() ?? '';
      if (c.isEmpty) {
        hasEmpty = true;
      } else {
        cats.add(c);
      }
    }
    _categories = cats.toList()..sort();
    _hasUncategorized = hasEmpty;
    // Default: all categories selected for fast 1-tap full export.
    _selectedCategories.addAll(_categories);
    if (_hasUncategorized) _selectedCategories.add('__none__');
  }

  List<Guest> get _categoryFilteredGuests {
    if (_selectedCategories.isEmpty) return const [];
    return widget.guests.where((g) {
      final c = g.category?.trim() ?? '';
      return c.isEmpty
          ? _selectedCategories.contains('__none__')
          : _selectedCategories.contains(c);
    }).toList();
  }

  List<Guest> get _selectedResultGuests {
    if (_mode == 0) return _categoryFilteredGuests;
    return widget.guests
        .where((g) => _selectedGuestIds.contains(g.id))
        .toList();
  }

  String get _resultLabel {
    if (_mode == 1) return 'Selected';
    final totalCatCount = _categories.length + (_hasUncategorized ? 1 : 0);
    if (_selectedCategories.length == totalCatCount ||
        _selectedCategories.isEmpty) {
      return '';
    }
    final names = _selectedCategories
        .map((c) => c == '__none__' ? 'Uncategorized' : c)
        .toList();
    if (names.length <= 2) return names.join(' & ');
    return '${names.length} Categories';
  }

  int _countForCategory(String key) {
    return widget.guests.where((g) {
      final c = g.category?.trim() ?? '';
      return key == '__none__' ? c.isEmpty : c == key;
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    final totalCatCount = _categories.length + (_hasUncategorized ? 1 : 0);
    final allCatsSelected = _selectedCategories.length == totalCatCount;
    final resultGuests = _selectedResultGuests;
    final q = _search.trim();

    final visibleGuests = widget.guests.where((g) {
      if (q.isEmpty) return true;
      return GujaratiSearch.matchesAny([g.name, g.mobile], q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.48,
      maxChildSize: 0.92,
      expand: false,
      builder: (ctx, scrollCtrl) => SafeArea(
        top: false,
        child: Column(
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
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Share Contacts',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Choose by category or pick individual guests',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            // Smooth Mode Switcher
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.softIvory,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.softBorder),
                ),
                child: LayoutBuilder(
                  builder: (_, constraints) => Stack(
                    children: [
                      AnimatedAlign(
                        alignment: Alignment(_mode == 0 ? -1.0 : 1.0, 0),
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: Container(
                          width: constraints.maxWidth / 2,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryMaroon,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _modeBtn(0, 'By Category'),
                          _modeBtn(1, 'Pick Guests'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _mode == 0
                    ? _buildCategoryView(
                        scrollCtrl,
                        allCatsSelected,
                        totalCatCount,
                      )
                    : _buildGuestPickerView(scrollCtrl, visibleGuests),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppTheme.softBorder)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: resultGuests.isEmpty
                      ? null
                      : () => Navigator.pop(ctx, (
                            guests: resultGuests,
                            label: _resultLabel,
                          )),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: Text(
                    resultGuests.isEmpty
                        ? 'Select Contacts to Share'
                        : 'Share ${resultGuests.length} ${resultGuests.length == 1 ? 'Contact' : 'Contacts'} (.xlsx)',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeBtn(int index, String label) {
    final active = _mode == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _mode = index),
        child: SizedBox(
          height: 34,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppTheme.textPrimary,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryView(
    ScrollController scrollCtrl,
    bool allSelected,
    int totalCatCount,
  ) {
    final keys = [
      ..._categories,
      if (_hasUncategorized) '__none__',
    ];
    return ListView(
      key: const ValueKey('share_cats'),
      controller: scrollCtrl,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        Row(
          children: [
            Text(
              'CATEGORIES ($totalCatCount)',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: AppTheme.textMuted,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () {
                setState(() {
                  if (allSelected) {
                    _selectedCategories.clear();
                  } else {
                    _selectedCategories.addAll(keys);
                  }
                });
              },
              child: Text(allSelected ? 'Clear All' : 'Select All'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: keys.map((key) {
            final selected = _selectedCategories.contains(key);
            final label = key == '__none__' ? 'Uncategorized' : key;
            final count = _countForCategory(key);
            return InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() {
                if (selected) {
                  _selectedCategories.remove(key);
                } else {
                  _selectedCategories.add(key);
                }
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8.5,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primaryMaroon
                      : AppTheme.softIvory,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected) ...[
                      const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: AppTheme.accentGoldLight,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      '$label ($count)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildGuestPickerView(
    ScrollController scrollCtrl,
    List<Guest> visibleGuests,
  ) {
    return Column(
      key: const ValueKey('share_guests'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search name or mobile...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (_selectedGuestIds.length == visibleGuests.length &&
                        visibleGuests.isNotEmpty) {
                      _selectedGuestIds.clear();
                    } else {
                      _selectedGuestIds.addAll(visibleGuests.map((g) => g.id));
                    }
                  });
                },
                child: const Text('All'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: scrollCtrl,
            itemCount: visibleGuests.length,
            itemBuilder: (_, i) {
              final g = visibleGuests[i];
              final checked = _selectedGuestIds.contains(g.id);
              return CheckboxListTile(
                value: checked,
                activeColor: AppTheme.primaryMaroon,
                title: Text(
                  g.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  [
                    Guest.formatMobile(g.mobile),
                    if (g.category != null && g.category!.isNotEmpty)
                      g.category!,
                  ].join(' • '),
                  style: const TextStyle(fontSize: 12),
                ),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selectedGuestIds.add(g.id);
                  } else {
                    _selectedGuestIds.remove(g.id);
                  }
                }),
              );
            },
          ),
        ),
      ],
    );
  }
}
