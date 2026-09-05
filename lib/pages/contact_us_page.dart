import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ContactUsPage extends StatefulWidget {
  final String email;
  final String githubUrl;

  const ContactUsPage({
    super.key,
    required this.email,
    required this.githubUrl,
  });

  @override
  State<ContactUsPage> createState() => _ContactUsPageState();
}

class _ContactUsPageState extends State<ContactUsPage> {
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _copy(BuildContext context, String label, String value) async {
    if (value.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label is not set.')),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: value.trim()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final email = widget.email.trim();
    final githubUrl = widget.githubUrl.trim();

    Future<void> copySupportTemplate() async {
      final isValid = _formKey.currentState?.validate() ?? false;
      if (!isValid) return;

      final subject = _subjectController.text.trim();
      final message = _messageController.text.trim();
      final now = DateTime.now();

      final template = StringBuffer()
        ..writeln('Support request')
        ..writeln('Subject: $subject')
        ..writeln('')
        ..writeln('Message:')
        ..writeln(message)
        ..writeln('')
        ..writeln('---')
        ..writeln('Contact: $email')
        ..writeln('GitHub: $githubUrl')
        ..writeln('Sent: ${now.toIso8601String()}');

      await Clipboard.setData(ClipboardData(text: template.toString()));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message template copied.')),
      );
    }

    Widget tile({
      required IconData icon,
      required String title,
      required String value,
      required VoidCallback onCopy,
    }) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.dividerColor.withValues(alpha: 0.65),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withAlpha(18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: theme.colorScheme.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value.isEmpty ? 'Not set' : value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onCopy,
              child: const Text('Copy'),
            ),
          ],
        ),
      );
    }

    Widget infoCard({
      required IconData icon,
      required String title,
      required String description,
    }) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.dividerColor.withValues(alpha: 0.65),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withAlpha(18),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: theme.colorScheme.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact Us'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              'Need help or want to share feedback?',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'We typically respond within 24–48 hours. For faster help, include the issue details and steps to reproduce.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 18),
            infoCard(
              icon: Icons.support_agent,
              title: 'Support',
              description:
                  'For account, routines, or sync issues, please send a short description of what happened and what you expected.',
            ),
            const SizedBox(height: 12),
            infoCard(
              icon: Icons.bug_report_outlined,
              title: 'Bug reports',
              description:
                  'Include the screen name, steps to reproduce, and any error message you saw. A screenshot is helpful too.',
            ),
            const SizedBox(height: 16),
            tile(
              icon: Icons.mail_outline,
              title: 'Email',
              value: email,
              onCopy: () => _copy(context, 'Email', email),
            ),
            const SizedBox(height: 12),
            tile(
              icon: Icons.code,
              title: 'GitHub',
              value: githubUrl,
              onCopy: () => _copy(context, 'GitHub link', githubUrl),
            ),
            const SizedBox(height: 18),
            Text(
              'Send a message',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _subjectController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Subject',
                      hintText: 'e.g. Can\'t start a session',
                    ),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Subject is required.';
                      if (value.length < 4) return 'Subject is too short.';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _messageController,
                    minLines: 4,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      labelText: 'Message',
                      hintText:
                          'Describe the issue, steps to reproduce, and what you expected.',
                    ),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Message is required.';
                      if (value.length < 12) return 'Please add more detail.';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: copySupportTemplate,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy message template'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
