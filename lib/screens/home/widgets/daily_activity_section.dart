import 'package:flutter/material.dart';

class DailyActivitySection extends StatelessWidget {
  final Widget pulse;

  const DailyActivitySection({
    super.key,
    required this.pulse,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Daily Activity',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        pulse,
      ],
    );
  }
}
