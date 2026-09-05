import 'package:flutter/material.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
    );
    final headingStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w800,
    );
    final bodyStyle = theme.textTheme.bodyMedium;

    Widget section(String heading, String body) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading, style: headingStyle),
            const SizedBox(height: 8),
            Text(body, style: bodyStyle),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text('Privacy Policy', style: titleStyle),
            const SizedBox(height: 8),
            Text(
              'This Privacy Policy explains how this fitness app collects, uses, and protects your information. By using the app, you agree to the practices described below.',
              style: bodyStyle,
            ),
            const SizedBox(height: 16),
            section(
              'Information we collect',
              'We may collect information you provide (such as profile details like name, height, weight, and workout preferences) and app usage information (such as routines, workouts, and session history).',
            ),
            section(
              'Health & fitness data',
              'If you choose to connect health integrations, the app may read fitness-related data (such as steps, activity minutes, or workouts) depending on your device permissions. You can revoke permissions at any time in your device settings.',
            ),
            section(
              'How we use your information',
              'We use your information to provide core app functionality, personalize your experience, track progress, and improve app quality and reliability.',
            ),
            section(
              'Data storage',
              'Your routines and workout history may be stored locally on your device. If you use sign-in/sync features, some data may be stored securely in cloud services to enable backup and multi-device access.',
            ),
            section(
              'Sharing',
              'We do not sell your personal information. We may share limited data only when required to provide services you use (for example cloud sync providers) or to comply with legal requirements.',
            ),
            section(
              'Security',
              'We use reasonable measures to protect your information. No method of transmission or storage is 100% secure, so we cannot guarantee absolute security.',
            ),
            section(
              'Your choices',
              'You can update your profile information inside the app, delete routines you created, and control device permissions. You may log out of your account at any time.',
            ),
            section(
              'Changes to this policy',
              'We may update this Privacy Policy from time to time. When we do, we will update the content shown in the app.',
            ),
            section(
              'Contact',
              'If you have questions about this policy, please contact us using the Contact Us option in the Profile page.',
            ),
          ],
        ),
      ),
    );
  }
}
