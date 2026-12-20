import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/card_service.dart';
import '../../state/app_store.dart';
import '../../theme/app_theme.dart';

class CardsTab extends StatefulWidget {
  final PrasangEvent event;
  final EventMember member;

  const CardsTab({
    super.key,
    required this.event,
    required this.member,
  });

  @override
  State<CardsTab> createState() => _CardsTabState();
}

class _CardsTabState extends State<CardsTab> {
  final Set<CardSlot> _busy = {};
  late final TextEditingController _msgCtrl;

  bool get _canManage => widget.member.role.canManageCards && widget.event.isActive;

  @override
  void initState() {
    super.initState();
    _msgCtrl = TextEditingController(text: widget.event.messageTemplate);
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(CardSlot slot, Future<void> Function() task) async {
    setState(() => _busy.add(slot));
    try {
      await task();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(slot));
    }
  }

  Future<void> _pasteDriveLink(CardAsset asset) async {
    final ctrl = TextEditingController(text: asset.driveUrl ?? '');
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Google Drive Link\n${asset.slot.label}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Set file access to "Anyone with the link → Viewer", then paste the link below.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Drive Share Link',
                hintText: 'https://drive.google.com/file/d/...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save Link'),
          ),
        ],
      ),
    );
    if (url == null || !mounted) return;

    final updated = asset.copyWith(
      driveUrl: url.isEmpty ? null : url,
      clearDrive: url.isEmpty,
      version: asset.version + 1,
    );
    await context.read<AppStore>().updateCardAsset(widget.event.id, updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Drive link saved!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text(
          '4 Invitation Card Slots',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Smart fallback: Phone Cache → Cloudinary (≤10 MB) → Google Drive Link → Pick Offline.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 12),
        ...CardSlot.values.map((slot) {
          final asset = widget.event.cards[slot]!;
          final busy = _busy.contains(slot);

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            slot.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        _statusBadge(asset),
                      ],
                    ),
                    if (asset.fileName != null || asset.hasCloudSource) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (asset.fileName != null)
                            _miniChip(Icons.insert_drive_file_outlined, asset.fileName!),
                          if (asset.cloudinaryUrl != null &&
                              asset.cloudinaryUrl!.isNotEmpty)
                            _miniChip(Icons.cloud_done_outlined, 'Cloudinary'),
                          if (asset.driveUrl != null && asset.driveUrl!.isNotEmpty)
                            _miniChip(Icons.add_to_drive_outlined, 'Drive Link'),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (busy)
                      const LinearProgressIndicator()
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (_canManage)
                            OutlinedButton.icon(
                              onPressed: () => _run(slot, () async {
                                final updated = await CardService.uploadToCloudinary(
                                  eventId: widget.event.id,
                                  current: asset,
                                  cloudName: store.cloudinaryCloudName,
                                  uploadPreset: store.cloudinaryUploadPreset,
                                );
                                await store.updateCardAsset(
                                    widget.event.id, updated);
                              }),
                              icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                              label: const Text('Cloudinary'),
                            ),
                          if (_canManage)
                            OutlinedButton.icon(
                              onPressed: () => _pasteDriveLink(asset),
                              icon: const Icon(Icons.link_rounded, size: 17),
                              label: const Text('Drive Link'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => _run(slot, () async {
                              final updated = await CardService.pickOfflineCard(
                                eventId: widget.event.id,
                                current: asset,
                              );
                              await store.updateCardAsset(widget.event.id, updated);
                            }),
                            icon: const Icon(Icons.folder_open_outlined, size: 17),
                            label: const Text('Pick Offline'),
                          ),
                          if (asset.hasCloudSource && !asset.hasLocalFile)
                            ElevatedButton.icon(
                              onPressed: () => _run(slot, () async {
                                final updated = await CardService.ensureLocalFile(
                                  eventId: widget.event.id,
                                  asset: asset,
                                );
                                await store.updateCardAsset(
                                    widget.event.id, updated);
                              }),
                              icon: const Icon(Icons.download_rounded, size: 17),
                              label: const Text('Cache Now'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        const Text(
          'WhatsApp Message Template',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Use {name} to automatically insert each guest\'s name.',
          style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _msgCtrl,
          maxLines: 3,
          enabled: _canManage,
          decoration: const InputDecoration(
            hintText: 'Namaste {name}, ...',
          ),
        ),
        if (_canManage) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () async {
                await store.updateMessageTemplate(
                    widget.event.id, _msgCtrl.text.trim());
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Message template saved.')),
                );
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save Template'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _statusBadge(CardAsset asset) {
    final (text, color) = asset.hasLocalFile
        ? ('Ready on Phone', AppTheme.successGreen)
        : asset.hasCloudSource
            ? ('Cloud Ready', AppTheme.infoBlue)
            : ('Not Set', Colors.orange.shade800);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget _miniChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.textMuted),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
        ],
      ),
    );
  }
}
