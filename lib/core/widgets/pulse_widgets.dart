import 'package:flutter/material.dart';

class PulseScaffold extends StatelessWidget {
  final Widget child;
  final bool useSafeArea;

  const PulseScaffold({
    super.key,
    required this.child,
    this.useSafeArea = true,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(24.0),
      child: child,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: useSafeArea ? SafeArea(child: content) : content,
    );
  }
}

class PulseHeading extends StatelessWidget {
  final String title;
  final String? subtitle;

  const PulseHeading({
    super.key,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: const TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 14,
            ),
          ),
        ],
      ],
    );
  }
}

class PulsePrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const PulsePrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}
