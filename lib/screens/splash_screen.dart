import 'dart:async';
import 'package:flutter/material.dart';
import 'chat_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // Animations you already had
  late final AnimationController _pulseCtrl;
  late final AnimationController _fadeCtrl;
  late final Animation<double> _pulse;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  // Image list (ensure these 3 files exist and are in pubspec)
  final List<String> _images = const [
    'assets/splash/frames/1.png',
    'assets/splash/frames/2.png',
    'assets/splash/frames/3.png',
  ];
  int _imgIndex = 0;
  Timer? _cycleTimer;

  // timings
  static const _switchEvery = Duration(milliseconds: 2200);
  static const _fadeDuration = Duration(milliseconds: 550);

  @override
  void initState() {
    super.initState();

    // pulse
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    // page fade + title slide
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _pulse = Tween<double>(begin: 0.94, end: 1.06)
        .chain(CurveTween(curve: Curves.easeInOut))
        .animate(_pulseCtrl);

    _fade = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    _slide = Tween<Offset>(begin: const Offset(0, .15), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_fadeCtrl);

    // Precache all frames so the first swap is smooth
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (final p in _images) {
        await precacheImage(AssetImage(p), context);
      }
    });

    // Start swapping
    _cycleTimer = Timer.periodic(_switchEvery, (_) {
      if (!mounted) return;
      setState(() => _imgIndex = (_imgIndex + 1) % _images.length);
    });

    _navigateToHome();
  }

  Future<void> _navigateToHome() async {
    // Give time to see at least 2-3 frames
    await Future.delayed(const Duration(milliseconds: 5000));
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ChatScreen()),
    );
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    _pulseCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cs.primary.withOpacity(0.95),
              cs.secondaryContainer.withOpacity(0.9),
            ],
          ),
        ),
        child: Stack(
          children: [
            // soft decorative blobs
            Positioned(
              top: -60,
              right: -40,
              child: _Blob(color: cs.onPrimary.withOpacity(.08), size: 180),
            ),
            Positioned(
              bottom: -50,
              left: -30,
              child: _Blob(color: cs.onPrimary.withOpacity(.06), size: 220),
            ),

            // content
            Center(
              child: FadeTransition(
                opacity: _fade,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Glowing badge + pulsing + cross-fade image
                    ScaleTransition(
                      scale: _pulse,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // glow ring
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: cs.onPrimary.withOpacity(.25),
                                  blurRadius: 60,
                                  spreadRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          // circular badge container
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  cs.primaryContainer,
                                  cs.primary.withOpacity(.85),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(.20),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: AnimatedSwitcher(
                              duration: _fadeDuration,
                              switchInCurve: Curves.easeInOut,
                              switchOutCurve: Curves.easeInOut,
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(opacity: anim, child: child),
                              child: Image.asset(
                                _images[_imgIndex],
                                key: ValueKey(_images[_imgIndex]),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Title + subtitle with slide-in
                    SlideTransition(
                      position: _slide,
                      child: Column(
                        children: [
                          Text(
                            'AI Chatbot',
                            style: TextStyle(
                              color: cs.onPrimary,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Powered by Qwen2.5',
                            style: TextStyle(
                              color: cs.onPrimary.withOpacity(.85),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              letterSpacing: .4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // bottom progress dots (subtle)
            Positioned(
              bottom: 36,
              left: 0,
              right: 0,
              child: Center(
                child: _BreatheDot(color: cs.onPrimary.withOpacity(.9)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// soft circular blob
class _Blob extends StatelessWidget {
  final Color color;
  final double size;
  const _Blob({required this.color, required this.size});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// breathing dot row
class _BreatheDot extends StatefulWidget {
  final Color color;
  const _BreatheDot({required this.color});
  @override
  State<_BreatheDot> createState() => _BreatheDotState();
}

class _BreatheDotState extends State<_BreatheDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
        ..repeat(reverse: true);
  late final Animation<double> _a =
      Tween(begin: .4, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)).animate(_c);

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          3,
          (i) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
