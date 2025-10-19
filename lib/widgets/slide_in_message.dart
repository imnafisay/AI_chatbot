import 'package:flutter/material.dart';

/// Wrap a message to slide in on (re)load.
/// isUser: true -> slide from RIGHT   | false -> from LEFT
/// index: 0..N for stagger
/// run: bump this number when switching chats to replay animations
class SlideInMessage extends StatefulWidget {
  final Widget child;
  final bool isUser;
  final int index;
  final int run;
  final Duration base;
  final Duration step;

  const SlideInMessage({
    super.key,
    required this.child,
    required this.isUser,
    required this.index,
    required this.run,
    this.base = const Duration(milliseconds: 280),
    this.step = const Duration(milliseconds: 70),
  });

  @override
  State<SlideInMessage> createState() => _SlideInMessageState();
}

class _SlideInMessageState extends State<SlideInMessage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: _duration);
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  Duration get _duration =>
      widget.base + widget.step * widget.index.clamp(0, 60);

  @override
  void initState() {
    super.initState();
    _configure();
    _c.forward();
  }

  @override
  void didUpdateWidget(covariant SlideInMessage old) {
    super.didUpdateWidget(old);
    if (old.run != widget.run) {
      _c.duration = _duration;
      _c
        ..reset()
        ..forward();
    }
  }

  void _configure() {
    final beginDx = widget.isUser ? 0.22 : -0.22;
    _slide = Tween<Offset>(begin: Offset(beginDx, 0), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_c);
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: FadeTransition(opacity: _fade, child: widget.child),
    );
  }
}
