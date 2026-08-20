import 'package:flutter/material.dart';

class PinDotsIndicator extends StatelessWidget {
  final int length;
  final int filledCount;

  const PinDotsIndicator({
    super.key,
    required this.length,
    required this.filledCount,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : Colors.black87;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(length, (i) {
        final filled = i < filledCount;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 1.5),
            ),
            alignment: Alignment.center,
            child: filled
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                  )
                : null,
          ),
        );
      }),
    );
  }
}