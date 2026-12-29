import 'dart:math';

import 'package:flutter/material.dart';

final appReady = ValueNotifier(false);

Widget logo(double size) => ClipRRect(
      borderRadius: BorderRadius.circular(size / 5),
      child: Image.asset('assets/logo.jpg',
          width: size, height: size, fit: BoxFit.cover),
    );

Widget logoTitle(String text) => Row(children: [
      logo(34),
      const SizedBox(width: 10),
      Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
    ]);

class Splash extends StatefulWidget {
  const Splash({super.key, required this.child});

  final Widget child;

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with TickerProviderStateMixin {
  late final wave = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat();
  late final level = AnimationController(
      vsync: this, duration: const Duration(seconds: 3));
  bool filled = false, gone = false;

  @override
  void initState() {
    super.initState();
    level.animateTo(0.9);
    appReady.addListener(finish);
  }

  Future<void> finish() async {
    if (!appReady.value) return;
    await level.animateTo(1, duration: const Duration(milliseconds: 900));
    if (mounted) setState(() => filled = true);
  }

  @override
  void dispose() {
    appReady.removeListener(finish);
    wave.dispose();
    level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      if (!gone)
        AnimatedOpacity(
          opacity: filled ? 0 : 1,
          duration: const Duration(milliseconds: 400),
          onEnd: () => setState(() => gone = true),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surface,
            child: Center(
              child: Stack(children: [
                Opacity(opacity: 0.2, child: logo(180)),
                AnimatedBuilder(
                  animation: Listenable.merge([wave, level]),
                  builder: (context, _) => ClipPath(
                    clipper: _Wave(level.value, wave.value),
                    child: logo(180),
                  ),
                ),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _Wave extends CustomClipper<Path> {
  _Wave(this.level, this.phase);

  final double level, phase;

  @override
  Path getClip(Size size) {
    final top = size.height * (1 - level);
    final height = 8 * (1 - level);
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += 4) {
      path.lineTo(
          x, top + sin((x / size.width + phase) * 2 * pi) * height);
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_Wave old) => true;
}