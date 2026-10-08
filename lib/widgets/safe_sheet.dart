import 'package:flutter/material.dart';

/// Pembungkus isi bottom sheet agar tidak tertutup bilah navigasi Android
/// (tombol back/home/recent atau garis gestur) maupun papan ketik.
class SafeSheet extends StatelessWidget {
  const SafeSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: media.viewInsets.bottom > 0
            ? media.viewInsets.bottom
            : media.viewPadding.bottom + 8,
      ),
      child: child,
    );
  }
}
