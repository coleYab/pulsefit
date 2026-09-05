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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final onSurfaceMuted = onSurface.withValues(alpha: 0.65);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        Text(
          title,
          style: TextStyle(
            color: onSurface,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: TextStyle(
              color: onSurfaceMuted,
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
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: theme.colorScheme.onPrimary,
        ),
        child: Text(label),
      ),
    );
  }
}
