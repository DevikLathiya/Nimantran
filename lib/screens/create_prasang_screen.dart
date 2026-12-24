import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/toast_service.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import 'event_dashboard_screen.dart';

class CreatePrasangScreen extends StatefulWidget {
  const CreatePrasangScreen({super.key});

  @override
  State<CreatePrasangScreen> createState() => _CreatePrasangScreenState();
}

class _CreatePrasangScreenState extends State<CreatePrasangScreen> {
  final _nameCtrl = TextEditingController();
  PrasangPreset? _selected;
  String? _error;
  String? _presetError;
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_creating) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a prasang name');
      return;
    }
    if (_selected == null) {
      setState(() => _presetError = 'Please choose an invitation card setup');
      return;
    }

    setState(() {
      _creating = true;
      _error = null;
      _presetError = null;
    });

    try {
      final event = await context.read<AppStore>().createEvent(
            name,
            cardGroups: _selected!.buildGroups(),
          );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EventDashboardScreen(eventId: event.id),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _creating = false);
      final msg = e.toString().contains('permission-denied')
          ? 'Firestore permission denied. Please publish the updated firestore.rules in Firebase Console.'
          : 'Could not create prasang: $e';
      AppToast.show(msg, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final previewGroups = _selected?.buildGroups() ?? const <CardGroupConfig>[];
    final totalSlots = previewGroups.fold<int>(
      0,
      (sum, g) => sum + g.options.length,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusIcons,
      child: Scaffold(
        backgroundColor: AppTheme.softIvory,
        body: Column(
          children: [
            // Matching Royal Wine Gradient Header
            Container(
              padding: EdgeInsets.fromLTRB(8, topPad + 8, 16, 16),
              decoration: const BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                    onPressed: _creating ? null : () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create Prasang',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'Name your event and choose card setup',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable Body
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                children: [
                  // Event Name Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.softBorder),
                      boxShadow: AppTheme.softShadow(opacity: 0.045),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PRASANG NAME',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _nameCtrl,
                          autofocus: false,
                          enabled: !_creating,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _submit(),
                          onChanged: (_) {
                            if (_error != null) setState(() => _error = null);
                          },
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'e.g., Patel Family Wedding',
                            prefixIcon: const Icon(
                              Icons.celebration_outlined,
                              size: 20,
                            ),
                            fillColor: AppTheme.softIvory,
                            errorText: _error,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  const BorderSide(color: AppTheme.softBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppTheme.primaryMaroon,
                                width: 1.6,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  const Padding(
                    padding: EdgeInsets.only(left: 2, bottom: 10),
                    child: Text(
                      'INVITATION CARD SETUP',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),

                  // Editorial Visual Preset Cards with miniature card-stack preview
                  ...PrasangPreset.values.map((preset) {
                    final active = _selected == preset;
                    final groups = preset.buildGroups();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _creating
                              ? null
                              : () => setState(() {
                                    _selected = preset;
                                    _presetError = null;
                                  }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: active
                                    ? AppTheme.primaryMaroon
                                    : AppTheme.softBorder,
                                width: active ? 1.8 : 1,
                              ),
                              boxShadow: active
                                  ? AppTheme.softShadow(
                                      color: AppTheme.primaryMaroon,
                                      opacity: 0.12,
                                    )
                                  : AppTheme.softShadow(opacity: 0.035),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Mini visual card-stack illustration
                                _PresetMiniPreview(
                                  preset: preset,
                                  active: active,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              preset.title,
                                              style: TextStyle(
                                                fontSize: 14.8,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.1,
                                                color: active
                                                    ? AppTheme.primaryMaroonDark
                                                    : AppTheme.textPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            child: active
                                                ? const Icon(
                                                    Icons.check_circle_rounded,
                                                    key: ValueKey('on'),
                                                    size: 21,
                                                    color:
                                                        AppTheme.primaryMaroon,
                                                  )
                                                : const Icon(
                                                    Icons
                                                        .radio_button_unchecked_rounded,
                                                    key: ValueKey('off'),
                                                    size: 21,
                                                    color: AppTheme.inputBorder,
                                                  ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      // Shows exact groups/counts created
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 5,
                                        children: groups.map((g) {
                                          final label = g.isSingleCard
                                              ? g.name
                                              : '${g.name} (${g.options.length})';
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? AppTheme.primaryMaroonSoft
                                                  : AppTheme.softIvory,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              label,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: active
                                                    ? AppTheme.primaryMaroon
                                                    : AppTheme.textMuted,
                                              ),
                                            ),
                                          );
                                        }).toList(),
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
                  }),

                  if (_presetError != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        _presetError!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                  if (_selected != null) ...[
                    const SizedBox(height: 4),
                    // Subtle info note
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGoldSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: Color(0xFF9A6F1C),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Creates ${previewGroups.length} ${previewGroups.length == 1 ? 'group' : 'groups'} ($totalSlots ${totalSlots == 1 ? 'card slot' : 'card slots'}). You can customize anytime in the Cards tab.',
                              style: const TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF7A5612),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Pinned Bottom CTA
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppTheme.softBorder)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _creating ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _creating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.arrow_forward_rounded, size: 19),
                    label: Text(
                      _creating ? 'Creating Prasang...' : 'Create Prasang',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetMiniPreview extends StatelessWidget {
  final PrasangPreset preset;
  final bool active;

  const _PresetMiniPreview({
    required this.preset,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final primary = active ? AppTheme.primaryMaroon : AppTheme.textMuted;
    final bg = active ? AppTheme.primaryMaroonSoft : AppTheme.softIvory;

    return Container(
      width: 58,
      height: 62,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: switch (preset) {
        PrasangPreset.general => _miniCard(
            color: Colors.white,
            border: primary.withValues(alpha: 0.45),
            child: Icon(Icons.mail_outline_rounded, size: 15, color: primary),
          ),
        PrasangPreset.engagement => _miniCard(
            color: Colors.white,
            border: primary.withValues(alpha: 0.45),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.favorite_rounded, size: 12, color: primary),
                const SizedBox(height: 3),
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniDot(Color(0xFF7D1935)),
                    SizedBox(width: 3),
                    _MiniDot(Color(0xFFC48F2E)),
                  ],
                ),
              ],
            ),
          ),
        PrasangPreset.marriageSeparate => SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.rotate(
                  angle: -0.18,
                  child: Transform.translate(
                    offset: const Offset(-6, 1),
                    child: _miniCard(
                      width: 24,
                      height: 32,
                      color: const Color(0xFFFBF5E7),
                      border: AppTheme.accentGold.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: 0.14,
                  child: Transform.translate(
                    offset: const Offset(6, 0),
                    child: _miniCard(
                      width: 24,
                      height: 32,
                      color: Colors.white,
                      border: primary.withValues(alpha: 0.6),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 11,
                        color: primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        PrasangPreset.marriageCombined => _miniCard(
            width: 32,
            height: 40,
            color: Colors.white,
            border: primary.withValues(alpha: 0.55),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniDot(Color(0xFFC48F2E)),
                    SizedBox(width: 3),
                    _MiniDot(Color(0xFF7D1935)),
                  ],
                ),
                SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniDot(Color(0xFFB45309)),
                    SizedBox(width: 3),
                    _MiniDot(Color(0xFF155EAB)),
                  ],
                ),
                SizedBox(height: 3),
                _MiniDot(Color(0xFF6B21A8)),
              ],
            ),
          ),
      },
    );
  }

  Widget _miniCard({
    double width = 30,
    double height = 38,
    required Color color,
    required Color border,
    Widget? child,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _MiniDot extends StatelessWidget {
  final Color color;

  const _MiniDot(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
