import 'package:flutter/material.dart';
import 'dart:async';

import 'package:onewinner/color/colors.dart';

class LinearCountdownButton extends StatefulWidget {
  final String text;
  final VoidCallback onPressed;
  final Color color;
  final double height;
  final double borderRadius;

  const LinearCountdownButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.color = const Color.fromARGB(255, 185, 197, 21),
    this.height = 42,
    this.borderRadius = 8,
  });

  @override
  State<LinearCountdownButton> createState() => _LinearCountdownButtonState();
}

class _LinearCountdownButtonState extends State<LinearCountdownButton> {
  bool _isActive = true;
  double _progress = 1.0; // 1.0 = 100%
  Timer? _timer;

  void _startCountdown() {
    setState(() {
      _isActive = false;
      _progress = 1.0;
    });

    _timer?.cancel();

    const totalSeconds = 60;
    const interval = Duration(milliseconds: 50);
    final steps = totalSeconds * 10; // 10 updates per second
    final decrement = 1.0 / steps;

    _timer = Timer.periodic(interval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _progress -= decrement;

        if (_progress <= 0.0) {
          _progress = 0.0;
          _isActive = true;
          timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _isActive
          ? () {
              widget.onPressed();
              _startCountdown();
            }
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 10, 0),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: widget.color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Linear Progress Background
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  height: widget.height,
                  width: MediaQuery.of(context).size.width * _progress,
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                  ),
                ),
              ),

              // Button Text
              Text(
                _isActive ? widget.text : "Remove Ads",
                style: TextStyle(
                  color: _isActive ? widget.color : primary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
