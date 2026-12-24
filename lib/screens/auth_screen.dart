import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _showEmailForm = false;
  bool _isSignUp = true;
  bool _googleLoading = false;
  bool _emailLoading = false;
  bool _obscure = true;
  String? _error;

  bool get _isBusy => _googleLoading || _emailLoading;

  late final AnimationController _introCtrl;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
    _cardFade = CurvedAnimation(parent: _introCtrl, curve: Curves.easeOut);
    _cardSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _googleLoading = true;
      _error = null;
    });

    final err = await context.read<AppStore>().signInWithGoogle();

    if (!mounted) return;
    setState(() {
      _googleLoading = false;
      _error = err;
    });
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _emailLoading = true;
      _error = null;
    });

    final store = context.read<AppStore>();
    final err = _isSignUp
        ? await store.signUpWithEmail(
            name: _nameCtrl.text,
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
          )
        : await store.signInWithEmail(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
          );

    if (!mounted) return;
    setState(() {
      _emailLoading = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightStatusIcons,
      child: Scaffold(
        backgroundColor: AppTheme.softIvory,
        body: SingleChildScrollView(
          child: Column(
            children: [
              // Split Royal Wine Curved Hero Banner + Overlapping Auth Card
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(24, topPad + 44, 24, 78),
                    decoration: const BoxDecoration(
                      gradient: AppTheme.heroGradient,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(36),
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Subtle concentric golden rings matching SplashScreen
                        const IgnorePointer(
                          child: SizedBox(
                            width: 240,
                            height: 240,
                            child: CustomPaint(painter: _AuthRingsPainter()),
                          ),
                        ),
                        Column(
                          children: [
                            Container(
                              width: 90,
                              height: 90,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: AppTheme.accentGoldLight
                                      .withValues(alpha: 0.65),
                                  width: 1.6,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.28),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Image.asset(
                                'assets/logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: 18),
                            const BrandWordmark(
                              fontSize: 38,
                              letterSpacing: 0.8,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Manage family invitations, cards, calls & Excel lists together.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Overlapping Floating Auth Card
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, topPad + 278, 20, 0),
                    child: FadeTransition(
                      opacity: _cardFade,
                      child: SlideTransition(
                        position: _cardSlide,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: AppTheme.softBorder),
                            boxShadow: AppTheme.softShadow(opacity: 0.1),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Welcome',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Sign in to access your prasangs',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Primary CTA: Google Sign-In
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed:
                                      _isBusy ? null : _signInWithGoogle,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primaryMaroon,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: _googleLoading
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 26,
                                              height: 26,
                                              padding: const EdgeInsets.all(4.5),
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const CustomPaint(
                                                painter: _GoogleLogoPainter(),
                                              ),
                                            ),
                                            const SizedBox(width: 11),
                                            const Text(
                                              'Continue with Google',
                                              style: TextStyle(
                                                fontSize: 15.2,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),

                              if (_error != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: Colors.red.shade200),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.error_outline_rounded,
                                        size: 17,
                                        color: Colors.red.shade700,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _error!,
                                          style: TextStyle(
                                            color: Colors.red.shade800,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Divider(color: AppTheme.softBorder),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'OR',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                        color: AppTheme.textMuted
                                            .withValues(alpha: 0.75),
                                      ),
                                    ),
                                  ),
                                  const Expanded(
                                    child: Divider(color: AppTheme.softBorder),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              // Secondary Email Toggle
                              Material(
                                color: AppTheme.softIvory,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: _isBusy
                                      ? null
                                      : () => setState(() {
                                            _showEmailForm = !_showEmailForm;
                                            _error = null;
                                          }),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppTheme.softBorder,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.email_outlined,
                                          size: 18,
                                          color: AppTheme.primaryMaroon,
                                        ),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'Continue with Email',
                                          style: TextStyle(
                                            fontSize: 13.8,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        AnimatedRotation(
                                          turns: _showEmailForm ? 0.5 : 0.0,
                                          duration:
                                              const Duration(milliseconds: 220),
                                          child: const Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 20,
                                            color: AppTheme.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // Collapsible Email/Password Form
                              AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: !_showEmailForm
                                    ? const SizedBox(width: double.infinity)
                                    : Padding(
                                        padding: const EdgeInsets.only(top: 16),
                                        child: Form(
                                          key: _formKey,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              // Smooth Sign In / Create Account Switcher
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(4),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.softIvory,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: LayoutBuilder(
                                                  builder: (_, c) => Stack(
                                                    children: [
                                                      AnimatedAlign(
                                                        alignment: Alignment(
                                                          _isSignUp ? 1.0 : -1.0,
                                                          0,
                                                        ),
                                                        duration:
                                                            const Duration(
                                                          milliseconds: 220,
                                                        ),
                                                        curve:
                                                            Curves.easeOutCubic,
                                                        child: Container(
                                                          width: c.maxWidth / 2,
                                                          height: 34,
                                                          decoration:
                                                              BoxDecoration(
                                                            color: Colors.white,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              9,
                                                            ),
                                                            boxShadow: AppTheme
                                                                .softShadow(
                                                              opacity: 0.06,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      Row(
                                                        children: [
                                                          _authSegment(
                                                            false,
                                                            'Sign In',
                                                          ),
                                                          _authSegment(
                                                            true,
                                                            'Create Account',
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              if (_isSignUp) ...[
                                                TextFormField(
                                                  controller: _nameCtrl,
                                                  textCapitalization:
                                                      TextCapitalization.words,
                                                  decoration: InputDecoration(
                                                    labelText: 'Your Name',
                                                    hintText: 'e.g., Devik',
                                                    prefixIcon: const Icon(
                                                      Icons.person_outline,
                                                    ),
                                                    fillColor:
                                                        AppTheme.softIvory,
                                                  ),
                                                  validator: (v) => _isSignUp &&
                                                          (v == null ||
                                                              v.trim().isEmpty)
                                                      ? 'Enter your name'
                                                      : null,
                                                ),
                                                const SizedBox(height: 10),
                                              ],
                                              TextFormField(
                                                controller: _emailCtrl,
                                                keyboardType:
                                                    TextInputType.emailAddress,
                                                decoration: InputDecoration(
                                                  labelText: 'Email Address',
                                                  hintText:
                                                      'e.g., devik@gmail.com',
                                                  prefixIcon: const Icon(
                                                    Icons.email_outlined,
                                                  ),
                                                  fillColor: AppTheme.softIvory,
                                                ),
                                                validator: (v) => (v == null ||
                                                        !v.contains('@'))
                                                    ? 'Enter a valid email'
                                                    : null,
                                              ),
                                              const SizedBox(height: 10),
                                              TextFormField(
                                                controller: _passwordCtrl,
                                                obscureText: _obscure,
                                                decoration: InputDecoration(
                                                  labelText: 'Password',
                                                  prefixIcon: const Icon(
                                                    Icons.lock_outline,
                                                  ),
                                                  fillColor: AppTheme.softIvory,
                                                  suffixIcon: IconButton(
                                                    icon: Icon(
                                                      _obscure
                                                          ? Icons.visibility_off
                                                          : Icons.visibility,
                                                    ),
                                                    onPressed: () => setState(
                                                      () =>
                                                          _obscure = !_obscure,
                                                    ),
                                                  ),
                                                ),
                                                validator: (v) => (v == null ||
                                                        v.length < 6)
                                                    ? 'At least 6 characters'
                                                    : null,
                                              ),
                                              const SizedBox(height: 14),
                                              SizedBox(
                                                width: double.infinity,
                                                height: 48,
                                                child: ElevatedButton.icon(
                                                  onPressed: _isBusy
                                                      ? null
                                                      : _submitEmail,
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        13,
                                                      ),
                                                    ),
                                                  ),
                                                  icon: _emailLoading
                                                      ? const SizedBox(
                                                          width: 18,
                                                          height: 18,
                                                          child:
                                                              CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: Colors.white,
                                                          ),
                                                        )
                                                      : const Icon(
                                                          Icons.login_rounded,
                                                          size: 18,
                                                        ),
                                                  label: Text(
                                                    _isSignUp
                                                        ? 'Create Account'
                                                        : 'Sign In',
                                                  ),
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
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 13.5,
                      color: AppTheme.textMuted.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Synced securely for your family',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textMuted.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _authSegment(bool isSignUp, String label) {
    final active = _isSignUp == isSignUp;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _isBusy
            ? null
            : () => setState(() {
                  _isSignUp = isSignUp;
                  _error = null;
                }),
        child: SizedBox(
          height: 34,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: active ? AppTheme.primaryMaroon : AppTheme.textMuted,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthRingsPainter extends CustomPainter {
  const _AuthRingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (int i = 1; i <= 3; i++) {
      paint.color = AppTheme.accentGoldLight.withValues(alpha: 0.14 - i * 0.03);
      canvas.drawCircle(center, 46.0 + i * 28.0, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp vector Google "G" mark without external image assets.
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.22;
    final rect = Offset(strokeWidth / 2, strokeWidth / 2) &
        Size(size.width - strokeWidth, size.height - strokeWidth);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red (top)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.35, 1.55, false, paint);
    // Yellow (left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.58, false, paint);
    // Green (bottom)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.78, 1.57, false, paint);
    // Blue (right + crossbar)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.02, 0.82, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final cy = size.height / 2;
    canvas.drawRect(
      Rect.fromLTRB(
        size.width * 0.5,
        cy - strokeWidth / 2,
        size.width,
        cy + strokeWidth / 2,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
