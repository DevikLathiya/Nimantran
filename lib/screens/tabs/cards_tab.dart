import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../models/models.dart';
import '../../services/card_service.dart';
import '../../services/share_service.dart';
import '../../services/toast_service.dart';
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
  static const _uuid = Uuid();
  final Set<String> _busy = {};
  late final TextEditingController _msgCtrl;

  bool get _canManage =>
      widget.member.role.canManageCards && widget.event.isActive;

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

  Future<void> _run(String key, Future<void> Function() task) async {
    setState(() => _busy.add(key));
    try {
      await task();
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _pasteDriveLink(CardAsset asset, String title) async {
    final ctrl = TextEditingController(text: asset.driveUrl ?? '');
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Drive Link • $title'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Set file access to "Anyone with the link → Viewer", then paste the link below.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Google Drive Link',
                hintText: 'https://drive.google.com/file/d/...',
                prefixIcon: Icon(Icons.link_rounded),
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

    final isChanged = (asset.driveUrl ?? '').trim() != url;
    final updated = asset.copyWith(
      driveUrl: url.isEmpty ? null : url,
      clearDrive: url.isEmpty,
      clearLocal: isChanged,
      version: asset.version + 1,
    );
    await context.read<AppStore>().updateCardAsset(widget.event.id, updated);
    if (!mounted) return;
    AppToast.show(
      url.isEmpty
          ? 'Drive link removed.'
          : 'Drive link saved! Tap "Download to Phone" to preview.',
      isSuccess: true,
    );
  }

  Future<void> _openCardSetupSheet() async {
    final groups = widget.event.cardGroups
        .map(
          (g) => g.copyWith(
            options: g.options.map((o) => o.copyWith()).toList(),
          ),
        )
        .toList();

    final saved = await showModalBottomSheet<List<CardGroupConfig>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (ctx) => _CardSetupSheet(
        initialGroups: groups,
        newId: () => _uuid.v4().substring(0, 8),
      ),
    );

    if (saved == null || saved.isEmpty || !mounted) return;
    await context.read<AppStore>().updateCardGroups(widget.event.id, saved);
    if (!mounted) return;
    AppToast.show('Card setup updated!', isSuccess: true);
  }

  void _insertNameToken() {
    final text = _msgCtrl.text;
    final sel = _msgCtrl.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, '{name}');
    _msgCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + 6),
    );
  }

  bool _isLocalHtml(CardAsset asset) {
    if (!asset.hasLocalFile) return false;
    return CardService.detectLocalExtension(asset.localPath!) == 'html';
  }

  bool _isImageAsset(CardAsset asset) {
    if (asset.hasLocalFile) {
      final realExt = CardService.detectLocalExtension(asset.localPath!);
      if (realExt == 'html' || realExt == '.pdf') return false;
      if (realExt == '.jpg' || realExt == '.png' || realExt == '.webp') {
        return true;
      }
    }
    final candidates = [
      asset.localPath,
      asset.fileName,
      asset.cloudinaryUrl,
    ].whereType<String>();
    for (final c in candidates) {
      final clean = c.split('?').first.toLowerCase();
      if (clean.endsWith('.jpg') ||
          clean.endsWith('.jpeg') ||
          clean.endsWith('.png') ||
          clean.endsWith('.webp')) {
        return true;
      }
    }
    return false;
  }

  bool _isPdfAsset(CardAsset asset) {
    if (asset.hasLocalFile) {
      final realExt = CardService.detectLocalExtension(asset.localPath!);
      if (realExt == '.pdf') return true;
      if (realExt == '.jpg' || realExt == '.png' || realExt == '.webp') {
        return false;
      }
    }
    final candidates = [
      asset.localPath,
      asset.fileName,
      asset.cloudinaryUrl,
    ].whereType<String>();
    for (final c in candidates) {
      final clean = c.split('?').first.toLowerCase();
      if (clean.endsWith('.pdf')) return true;
    }
    return false;
  }

  Future<void> _evictImageCache(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      await FileImage(File(path)).evict();
    } catch (_) {}
  }

  String? _networkPreviewUrl(CardAsset asset) {
    if (asset.cloudinaryUrl != null && asset.cloudinaryUrl!.trim().isNotEmpty) {
      return asset.cloudinaryUrl!.trim();
    }
    if (asset.driveUrl != null && asset.driveUrl!.trim().isNotEmpty) {
      return CardService.toGoogleDriveThumbnailUrl(asset.driveUrl!) ??
          CardService.toGoogleDriveDirectUrl(asset.driveUrl!);
    }
    return null;
  }

  Future<void> _previewAsset(CardAsset asset, String title) async {
    final hasValidLocal = asset.hasLocalFile && !_isLocalHtml(asset);
    final netUrl = _networkPreviewUrl(asset);
    final isPdf = _isPdfAsset(asset);
    final isImg = _isImageAsset(asset);

    if (!hasValidLocal && netUrl == null) {
      if (_isLocalHtml(asset) && mounted) {
        AppToast.show(
          'Downloaded file was a Google Drive webpage (not the image/PDF). '
          'Set Drive access to "Anyone with the link → Viewer" and tap "Re-download".',
          isError: true,
        );
      }
      return;
    }

    if (isPdf || (!isImg && !hasValidLocal && netUrl != null)) {
      final externalUrl = (asset.cloudinaryUrl?.trim().isNotEmpty == true)
          ? asset.cloudinaryUrl!.trim()
          : (asset.driveUrl?.trim().isNotEmpty == true)
              ? asset.driveUrl!.trim()
              : null;
      if (externalUrl != null) {
        final uri = Uri.parse(externalUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          return;
        }
      }
      if (hasValidLocal) {
        await ShareService.shareFiles(
          filePaths: [asset.localPath!],
          message: title,
        );
        return;
      }
      if (!mounted) return;
      AppToast.show('Could not open preview for this file.', isError: true);
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (asset.fileName != null)
                            Text(
                              asset.fileName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: hasValidLocal
                        ? Image.file(
                            File(asset.localPath!),
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const _PreviewError(),
                          )
                        : Image.network(
                            netUrl!,
                            fit: BoxFit.contain,
                            loadingBuilder: (_, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              );
                            },
                            errorBuilder: (_, _, _) => const _PreviewError(),
                          ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Pinch to zoom • Drag to pan',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final groups = widget.event.cardGroups;
    int total = 0;
    int readyCount = 0;
    for (final g in groups) {
      for (final o in g.options) {
        total++;
        final a = widget.event.assetFor(cardAssetKey(g.id, o.id));
        if (a.hasLocalFile || a.hasCloudSource) readyCount++;
      }
    }

    final progress = total == 0 ? 0.0 : (readyCount / total).clamp(0.0, 1.0);
    final allReady = total > 0 && readyCount == total;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        // Classic Animated Readiness Overview Card
        _AnimatedReveal(
          delayMs: 0,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.softBorder, width: 1.1),
              boxShadow: AppTheme.softShadow(opacity: 0.06),
            ),
            child: Row(
              children: [
                // Smooth animated circular readiness gauge
                SizedBox(
                  width: 58,
                  height: 58,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: value,
                          strokeWidth: 5.5,
                          strokeCap: StrokeCap.round,
                          backgroundColor: AppTheme.neutralPill,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            allReady
                                ? AppTheme.successGreen
                                : AppTheme.accentGold,
                          ),
                        ),
                        Icon(
                          allReady
                              ? Icons.check_rounded
                              : Icons.style_outlined,
                          size: 22,
                          color: allReady
                              ? AppTheme.successGreen
                              : AppTheme.primaryMaroon,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        allReady
                            ? 'All Cards Ready'
                            : '$readyCount of $total Ready',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${groups.length} ${groups.length == 1 ? 'group' : 'groups'} • tap any ready card to preview',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_canManage)
                  Material(
                    color: AppTheme.softIvory,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _openCardSetupSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.softBorder),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color: AppTheme.primaryMaroon,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Setup',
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
          ),
        ),
        const SizedBox(height: 20),

        // Dynamic Groups & Slots with subtle staggered entrance
        ...groups.asMap().entries.map((entry) {
          final groupIdx = entry.key;
          final group = entry.value;
          return _AnimatedReveal(
            delayMs: 60 + (groupIdx * 70),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(
                    group.name,
                    group.isSingleCard
                        ? Icons.mail_outline_rounded
                        : Icons.collections_bookmark_outlined,
                    count: group.options.length,
                  ),
                  const SizedBox(height: 10),
                  if (group.options.length == 1)
                    _AnimatedReveal(
                      delayMs: 90 + (groupIdx * 70),
                      child: _buildGalleryCard(
                        store: store,
                        assetKey: cardAssetKey(
                          group.id,
                          group.options.first.id,
                        ),
                        title: group.name,
                        accent: group.options.first.color,
                        isWideHero: true,
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: group.options.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 11,
                        mainAxisSpacing: 11,
                        childAspectRatio: 0.78,
                      ),
                      padding: EdgeInsets.zero,
                      itemBuilder: (_, optIdx) {
                        final option = group.options[optIdx];
                        final key = cardAssetKey(group.id, option.id);
                        return _AnimatedReveal(
                          delayMs: 90 + (groupIdx * 60) + (optIdx * 45),
                          child: _buildGalleryCard(
                            store: store,
                            assetKey: key,
                            title: option.label,
                            accent: option.color,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        }),

        // Classic WhatsApp Message Template Card
        _AnimatedReveal(
          delayMs: 180 + (groups.length * 60),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.softBorder, width: 1.1),
              boxShadow: AppTheme.softShadow(opacity: 0.05),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.successGreenSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                        color: AppTheme.successGreen,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Invitation Message',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Auto-fills each guest\'s name on WhatsApp',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_canManage)
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _insertNameToken,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGoldSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppTheme.accentGold.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Text(
                            '+ {name}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF9A6F1C),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _msgCtrl,
                  maxLines: 3,
                  enabled: _canManage,
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                  decoration: InputDecoration(
                    hintText: 'Namaste {name}, please accept our invitation...',
                    fillColor: AppTheme.softIvory,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppTheme.softBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppTheme.primaryMaroon,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                if (_canManage) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        await store.updateMessageTemplate(
                          widget.event.id,
                          _msgCtrl.text.trim(),
                        );
                        if (!context.mounted) return;
                        AppToast.show('Message template saved.',
                            isSuccess: true);
                      },
                      icon: const Icon(Icons.save_outlined, size: 17),
                      label: const Text('Save Message'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title, IconData icon, {int? count}) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppTheme.primaryMaroon),
          const SizedBox(width: 7),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
              color: AppTheme.textPrimary,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
              decoration: BoxDecoration(
                color: AppTheme.neutralPill,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGalleryCard({
    required AppStore store,
    required String assetKey,
    required String title,
    required Color accent,
    bool isWideHero = false,
  }) {
    final asset = widget.event.assetFor(assetKey);
    final busy = _busy.contains(assetKey);
    final invalidLocal = _isLocalHtml(asset);
    final isSet = asset.isConfigured;
    final needsDownload =
        asset.hasCloudSource && (!asset.hasLocalFile || invalidLocal);
    final canPreview =
        (asset.hasLocalFile && !invalidLocal) || asset.hasCloudSource;
    final isPdf = _isPdfAsset(asset);
    final isImg = _isImageAsset(asset);
    final netUrl = _networkPreviewUrl(asset);

    Future<void> uploadCloud() => _run(assetKey, () async {
          final updated = await CardService.uploadToCloudinary(
            eventId: widget.event.id,
            current: asset,
            cloudName: store.cloudinaryCloudName,
            uploadPreset: store.cloudinaryUploadPreset,
          );
          await _evictImageCache(updated.localPath);
          await store.updateCardAsset(widget.event.id, updated);
        });

    Future<void> pickOffline() => _run(assetKey, () async {
          final updated = await CardService.pickOfflineCard(
            eventId: widget.event.id,
            current: asset,
          );
          await _evictImageCache(updated.localPath);
          await store.cacheLocalCardAsset(widget.event.id, updated);
        });

    Future<void> downloadFromCloud({bool force = false}) =>
        _run(assetKey, () async {
          final updated = await CardService.ensureLocalFile(
            eventId: widget.event.id,
            asset: asset,
            forceDownload: force,
          );
          await _evictImageCache(updated.localPath);
          await store.cacheLocalCardAsset(widget.event.id, updated);
        });

    Widget previewStage = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.14),
            accent.withValues(alpha: 0.05),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (invalidLocal)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 32,
                    color: const Color(0xFFB45309).withValues(alpha: 0.9),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Link error',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            )
          else if (isImg && asset.hasLocalFile)
            Image.file(
              File(asset.localPath!),
              key: ValueKey('${asset.localPath}_${asset.version}'),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _emptyGalleryArt(
                accent,
                isCloudPending: asset.hasCloudSource,
              ),
            )
          else if (netUrl != null && (!isPdf || asset.driveUrl != null))
            Image.network(
              netUrl,
              key: ValueKey('${netUrl}_${asset.version}'),
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) {
                if (progress == null) return child;
                return Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: accent,
                    ),
                  ),
                );
              },
              errorBuilder: (_, _, _) => _emptyGalleryArt(
                accent,
                isCloudPending: asset.hasCloudSource,
              ),
            )
          else if (isPdf)
            Container(
              color: const Color(0xFFFDF2F2),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCE4E4),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        size: 28,
                        color: Color(0xFFC62828),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'PDF CARD',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Color(0xFFC62828),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            _emptyGalleryArt(accent, isCloudPending: asset.hasCloudSource),

          // Subtle gradient scrim for top badges when preview is shown
          if (((isImg && asset.hasLocalFile) ||
                  (netUrl != null && (!isPdf || asset.driveUrl != null))) &&
              !invalidLocal)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.34),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

          // Top-left status badge (only overlay on real preview/PDF/error; empty frame shows it centered)
          if (isSet || invalidLocal)
            Positioned(
              top: 8,
              left: 8,
              child: _statusBadge(asset),
            ),

          // Top-right menu button when card is set
          if (isSet)
            Positioned(
              top: 4,
              right: 4,
              child: PopupMenuButton<String>(
                tooltip: 'Card options',
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 8,
                offset: const Offset(0, 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppTheme.softBorder),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'offline':
                      pickOffline();
                      break;
                    case 'drive':
                      _pasteDriveLink(asset, title);
                      break;
                    case 'upload':
                      uploadCloud();
                      break;
                    case 'redownload':
                      downloadFromCloud(force: true);
                      break;
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'offline',
                    height: 40,
                    child: Row(
                      children: [
                        Icon(Icons.folder_open_outlined,
                            size: 18, color: AppTheme.textPrimary),
                        SizedBox(width: 10),
                        Text('Pick Offline'),
                      ],
                    ),
                  ),
                  if (_canManage) ...[
                    const PopupMenuItem(
                      value: 'drive',
                      height: 40,
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded,
                              size: 18, color: AppTheme.primaryMaroon),
                          SizedBox(width: 10),
                          Text('Change Link'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'upload',
                      height: 40,
                      child: Row(
                        children: [
                          Icon(Icons.cloud_upload_outlined,
                              size: 18, color: AppTheme.primaryMaroon),
                          SizedBox(width: 10),
                          Text('Upload Cloud'),
                        ],
                      ),
                    ),
                  ],
                  if (asset.hasCloudSource)
                    const PopupMenuItem(
                      value: 'redownload',
                      height: 40,
                      child: Row(
                        children: [
                          Icon(Icons.refresh_rounded,
                              size: 18, color: AppTheme.textPrimary),
                          SizedBox(width: 10),
                          Text('Re-download'),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.more_horiz_rounded,
                    size: 17,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ),

          if (busy)
            Container(
              color: Colors.white.withValues(alpha: 0.72),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.6),
              ),
            ),
        ],
      ),
    );

    final cardContent = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.softBorder, width: 1.1),
        boxShadow: AppTheme.softShadow(opacity: 0.07),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Portrait Preview Stage
          if (isWideHero)
            SizedBox(height: 150, child: previewStage)
          else
            Expanded(flex: 6, child: previewStage),

          // Bottom Clean Footer
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: isWideHero ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                if (needsDownload)
                  _actionButton(
                    icon: invalidLocal
                        ? Icons.refresh_rounded
                        : Icons.download_rounded,
                    label: invalidLocal ? 'Retry' : 'Download',
                    primary: true,
                    onTap: () => downloadFromCloud(force: invalidLocal),
                  )
                else if (!isSet)
                  Row(
                    children: [
                      Expanded(
                        child: _compactIconAction(
                          icon: Icons.folder_open_outlined,
                          tooltip: 'Offline',
                          label: 'Offline',
                          onTap: pickOffline,
                        ),
                      ),
                      if (_canManage) ...[
                        const SizedBox(width: 5),
                        Expanded(
                          child: _compactIconAction(
                            icon: Icons.link_rounded,
                            tooltip: 'Link',
                            label: 'Link',
                            onTap: () => _pasteDriveLink(asset, title),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: _compactIconAction(
                            icon: Icons.cloud_upload_outlined,
                            tooltip: 'Upload',
                            label: 'Upload',
                            onTap: uploadCloud,
                          ),
                        ),
                      ],
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          asset.fileName ?? 'Tap to preview',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return _PressableCard(
      onTap: canPreview ? () => _previewAsset(asset, title) : null,
      child: cardContent,
    );
  }

  Widget _emptyGalleryArt(Color accent, {bool isCloudPending = false}) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: accent.withValues(alpha: 0.28),
            width: 1.2,
          ),
          color: Colors.white.withValues(alpha: 0.55),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCloudPending
                      ? Icons.cloud_done_outlined
                      : Icons.mark_email_unread_outlined,
                  size: 22,
                  color: accent,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: isCloudPending
                      ? AppTheme.infoBlueSoft
                      : AppTheme.accentGoldSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (isCloudPending
                            ? AppTheme.infoBlue
                            : AppTheme.accentGold)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  isCloudPending ? 'Linked' : 'Not Set',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isCloudPending
                        ? AppTheme.infoBlue
                        : const Color(0xFF9A6F1C),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _compactIconAction({
    required IconData icon,
    required String tooltip,
    required String label,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppTheme.softIvory,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Container(
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppTheme.softBorder),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 13.5, color: AppTheme.primaryMaroon),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    return Material(
      color: primary ? AppTheme.primaryMaroon : AppTheme.softIvory,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: primary ? null : Border.all(color: AppTheme.softBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15.5,
                color: primary ? AppTheme.accentGoldLight : AppTheme.primaryMaroon,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w700,
                  color: primary ? Colors.white : AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusBadge(CardAsset asset) {
    final invalidLocal = _isLocalHtml(asset);
    final (text, icon, color, bg) = invalidLocal
        ? (
            'Retry',
            Icons.warning_amber_rounded,
            const Color(0xFFB45309),
            const Color(0xFFFEF3C7),
          )
        : asset.hasLocalFile
            ? (
                'On Phone',
                Icons.check_circle_rounded,
                AppTheme.successGreen,
                AppTheme.successGreenSoft,
              )
            : asset.hasCloudSource
                ? (
                    'Cloud',
                    Icons.cloud_done_rounded,
                    AppTheme.infoBlue,
                    AppTheme.infoBlueSoft,
                  )
                : (
                    'Not Set',
                    Icons.error_outline_rounded,
                    const Color(0xFFB45309),
                    const Color(0xFFFEF3C7),
                  );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSetupSheet extends StatefulWidget {
  final List<CardGroupConfig> initialGroups;
  final String Function() newId;

  const _CardSetupSheet({
    required this.initialGroups,
    required this.newId,
  });

  @override
  State<_CardSetupSheet> createState() => _CardSetupSheetState();
}

class _CardSetupSheetState extends State<_CardSetupSheet> {
  late List<CardGroupConfig> _groups = List.of(widget.initialGroups);

  Future<String?> _promptText({
    required String title,
    required String label,
    String initial = '',
    String hint = '',
  }) async {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isEmpty) return;
              Navigator.pop(ctx, v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _addGroup() async {
    final name = await _promptText(
      title: 'Add Card Group',
      label: 'Card Group Name',
      hint: 'e.g., Ganesh Notru, Reception',
    );
    if (name == null) return;
    setState(() {
      _groups.add(
        CardGroupConfig(
          id: 'g_${widget.newId()}',
          name: name,
          options: [
            CardOptionConfig(
              id: 'o_${widget.newId()}',
              label: 'Card',
              colorHex: kCardAccentPalette[_groups.length % kCardAccentPalette.length],
            ),
          ],
        ),
      );
    });
  }

  Future<void> _renameGroup(int gi) async {
    final name = await _promptText(
      title: 'Rename Card Group',
      label: 'Group Name',
      initial: _groups[gi].name,
    );
    if (name == null) return;
    setState(() => _groups[gi] = _groups[gi].copyWith(name: name));
  }

  Future<void> _addOption(int gi) async {
    final label = await _promptText(
      title: 'Add Card Type',
      label: 'Type Name',
      hint: 'e.g., Sajode, Sarvo, Sarvo + GN Sajode',
    );
    if (label == null) return;
    final opts = List<CardOptionConfig>.from(_groups[gi].options);
    opts.add(
      CardOptionConfig(
        id: 'o_${widget.newId()}',
        label: label,
        colorHex: kCardAccentPalette[opts.length % kCardAccentPalette.length],
      ),
    );
    setState(() => _groups[gi] = _groups[gi].copyWith(options: opts));
  }

  Future<void> _renameOption(int gi, int oi) async {
    final label = await _promptText(
      title: 'Rename Card Type',
      label: 'Type Name',
      initial: _groups[gi].options[oi].label,
    );
    if (label == null) return;
    final opts = List<CardOptionConfig>.from(_groups[gi].options);
    opts[oi] = opts[oi].copyWith(label: label, shortLabel: label);
    setState(() => _groups[gi] = _groups[gi].copyWith(options: opts));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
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
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryMaroonSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: AppTheme.primaryMaroon,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Card Setup',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Customize card groups & types',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'QUICK PRESETS',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: PrasangPreset.values.map((p) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () =>
                                  setState(() => _groups = p.buildGroups()),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.softIvory,
                                  borderRadius: BorderRadius.circular(999),
                                  border:
                                      Border.all(color: AppTheme.softBorder),
                                ),
                                child: Text(
                                  p.title,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'CARD GROUPS & TYPES',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: _addGroup,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryMaroonSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: AppTheme.primaryMaroon,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Add Group',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryMaroon,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(_groups.length, (gi) {
                      final g = _groups[gi];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.softBorder),
                            boxShadow: AppTheme.softShadow(opacity: 0.045),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      g.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.softIvory,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${g.options.length}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                      color: AppTheme.textMuted,
                                    ),
                                    onPressed: () => _renameGroup(gi),
                                  ),
                                  if (_groups.length > 1)
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: Color(0xFFC62828),
                                      ),
                                      onPressed: () =>
                                          setState(() => _groups.removeAt(gi)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: [
                                  ...List.generate(g.options.length, (oi) {
                                    final opt = g.options[oi];
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: () => _renameOption(gi, oi),
                                      child: Container(
                                        padding: const EdgeInsets.fromLTRB(
                                          10,
                                          6,
                                          8,
                                          6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: opt.color
                                              .withValues(alpha: 0.09),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                color: opt.color,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              opt.label,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: opt.color,
                                              ),
                                            ),
                                            if (g.options.length > 1) ...[
                                              const SizedBox(width: 5),
                                              GestureDetector(
                                                onTap: () {
                                                  final opts = List<
                                                      CardOptionConfig>.from(
                                                    g.options,
                                                  )..removeAt(oi);
                                                  setState(
                                                    () => _groups[gi] = g
                                                        .copyWith(
                                                            options: opts),
                                                  );
                                                },
                                                child: Icon(
                                                  Icons.close_rounded,
                                                  size: 14,
                                                  color: opt.color
                                                      .withValues(alpha: 0.7),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () => _addOption(gi),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.softIvory,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: AppTheme.softBorder,
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.add_rounded,
                                            size: 14,
                                            color: AppTheme.textPrimary,
                                          ),
                                          SizedBox(width: 3),
                                          Text(
                                            'Add Type',
                                            style: TextStyle(
                                              fontSize: 11.8,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppTheme.softBorder)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, _groups),
                      child: const Text('Save Card Setup'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewError extends StatelessWidget {
  const _PreviewError();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
          SizedBox(height: 10),
          Text(
            'Could not load preview image.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _AnimatedReveal extends StatefulWidget {
  final Widget child;
  final int delayMs;

  const _AnimatedReveal({
    required this.child,
    this.delayMs = 0,
  });

  @override
  State<_AnimatedReveal> createState() => _AnimatedRevealState();
}

class _AnimatedRevealState extends State<_AnimatedReveal> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      offset: _visible ? Offset.zero : const Offset(0, 0.06),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: _visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class _PressableCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _PressableCard({
    required this.child,
    this.onTap,
  });

  @override
  State<_PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<_PressableCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
