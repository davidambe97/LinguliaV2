import 'package:flutter/material.dart';

class SpinningAnimationTwo extends StatefulWidget {
  @override
  _SpinningAnimationTwoState createState() => _SpinningAnimationTwoState();
}

class _SpinningAnimationTwoState extends State<SpinningAnimationTwo>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 5),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller!,
      builder: (context, child) {
        int frameIndex = (_controller!.value * 41).floor() % 41;
        return Container(
          color: Colors.white,child: Image.asset(
          'assets/image/alert/pushnots4-$frameIndex (dragged).tiff', // Update with your image path
          fit: BoxFit.contain,
          width: 220,
          gaplessPlayback: true,
        ),
        );
      },
    );
  }
}