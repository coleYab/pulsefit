import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'dart:ui';
import 'dart:io';
import 'package:gym_app/core/theme/theme_controller.dart';
import 'package:provider/provider.dart';
import 'package:gym_app/pages/privacy_policy_page.dart';
import 'package:gym_app/pages/contact_us_page.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:gym_app/data/app_settings_repository.dart';
import 'package:gym_app/core/onboarding/tour_targets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:gym_app/pages/workout_progress_page.dart';

class ProfilePage extends StatefulWidget {
  final bool showScaffold;

  const ProfilePage({super.key, this.showScaffold = true});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  String _gender = 'male';
  String _goal = 'maintain';
  String _experience = 'beginner';

  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  bool _popupNotifications = true;
  bool _healthAppSyncEnabled = true;
  bool _toggleBusy = false;

  final Health _health = Health();

  static const String _settingsBoxName = 'settings_box';

  String _profileImageKeyForUid(String uid) => 'profile_image_path_$uid';

  String _popupKeyForUid(String uid) => 'popup_notifications_enabled_$uid';

  final AppSettingsRepository _appSettingsRepository = AppSettingsRepository();

  String? _profileImagePath;

  Future<void> _pickProfileImage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final ext = picked.path.contains('.')
          ? picked.path.substring(picked.path.lastIndexOf('.'))
          : '.jpg';
      final fileName = 'profile_${user.uid}_${DateTime.now().millisecondsSinceEpoch}$ext';
      final savedPath = '${dir.path}/$fileName';

      await File(picked.path).copy(savedPath);

      final settings = await Hive.openBox(_settingsBoxName);
      await settings.put(_profileImageKeyForUid(user.uid), savedPath);
      if (!mounted) return;
      setState(() {
        _profileImagePath = savedPath;
      });
    } catch (_) {
      // ignore
    }

  }

  Future<bool> _requestHealthConnectPermission() async {
    try {
      await _health.configure();
    } catch (_) {
      // ignore
    }

    final types = <HealthDataType>[
      HealthDataType.STEPS,
      HealthDataType.ACTIVE_ENERGY_BURNED,
      HealthDataType.TOTAL_CALORIES_BURNED,
      HealthDataType.BASAL_ENERGY_BURNED,
    ];
    final permissions =
        types.map((_) => HealthDataAccess.READ).toList(growable: false);

    try {
      final hasPerm =
          await _health.hasPermissions(types, permissions: permissions) ?? false;
      if (hasPerm) return true;
    } catch (_) {
      // ignore
    }

    try {
      final granted = await _health.requestAuthorization(
        types,
        permissions: permissions,
      );
      return granted;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<bool> _confirmDisableHealthSync() async {
    bool acknowledged = false;

    final platform = Theme.of(context).platform;
    final platformName = platform == TargetPlatform.iOS ? 'Apple Health' : 'Samsung Health / Health Connect';

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Disable Health App Sync?'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'When Health App Sync is enabled, the app can read activity data (like steps and active calories) from $platformName to power your daily activity cards and progress summaries.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.80),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'If you disable this feature:',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• Steps and calorie data may no longer update automatically.\n'
                      '• Some charts and summaries may show limited or demo values.\n'
                      '• You can re-enable it anytime from Profile.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.75),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CheckboxListTile(
                      value: acknowledged,
                      onChanged: (v) {
                        setDialogState(() {
                          acknowledged = v ?? false;
                        });
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('I understand the impact of disabling Health App Sync.'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: acknowledged ? () => Navigator.of(context).pop(true) : null,
                  child: const Text('Disable'),
                ),
              ],
            );
          },
        );
      },
    );

    return result ?? false;
  }

  Future<bool> _confirmEnableHealthSyncSetup() async {
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.iOS) {
      return true;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Before connecting Health App Sync'),
          content: const Text(
            'To sync activity into PulseFit:\n\n'
            '1. Install Health Connect\n'
            '2. Enable Samsung Health -> Health Connect sync\n'
            '3. Allow PulseFit access when prompted',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<void> _openPersonalData() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PersonalDataPage(
          initialName: _nameController.text,
          initialAge: _ageController.text,
          initialHeight: _heightController.text,
          initialWeight: _weightController.text,
          initialGender: _gender,
          initialGoal: _goal,
          initialExperience: _experience,
          isSaving: _isSaving,
          error: _error,
          onSave: (payload) async {
            setState(() {
              _nameController.text = payload.name;
              _ageController.text = payload.age;
              _heightController.text = payload.height;
              _weightController.text = payload.weight;
              _gender = payload.gender;
              _goal = payload.goal;
              _experience = payload.experience;
            });
            await _saveProfile();
          },
        ),
      ),
    );
  }

  String _capitalize(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return t;
    return '${t[0].toUpperCase()}${t.substring(1)}';
  }

  Widget _sectionLabel(String title) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: isLight
              ? const Color(0xFF64748B)
              : theme.colorScheme.onSurface.withValues(alpha: 0.55),
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _menuItem({
    Key? tileKey,
    required IconData icon,
    required String title,
    String? value,
    bool destructive = false,
    bool hasToggle = false,
    bool toggleState = false,
    ValueChanged<bool>? onToggle,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final onSurface = theme.colorScheme.onSurface;
    final titleColor =
        destructive ? const Color(0xFFEF4444) : onSurface;

    final iconBg = destructive
        ? const Color(0x33EF4444)
        : (isLight ? const Color(0xFFF1F5F9) : theme.cardColor);
    final iconColor = destructive
        ? const Color(0xFFEF4444)
        : (isLight ? const Color(0xFF64748B) : onSurface.withValues(alpha: 0.65));

    final menuBg = isLight ? Colors.white : theme.cardColor;
    final menuBorderColor =
        isLight ? const Color(0xFFE2E8F0) : theme.dividerColor.withValues(alpha: 0.35);
    final chevronColor = isLight
        ? const Color(0xFFCBD5E1)
        : onSurface.withValues(alpha: 0.35);
    final shadow = isLight
        ? [
            const BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ]
        : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          key: tileKey,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: menuBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: menuBorderColor,
            ),
            boxShadow: shadow,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (value != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              if (hasToggle)
                Switch(
                  value: toggleState,
                  onChanged: (v) => onToggle?.call(v),
                  activeThumbColor: theme.colorScheme.primary,
                )
              else if (!destructive)
                Icon(
                  Icons.chevron_right,
                  color: chevronColor,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Not logged in';
      });
      return;
    }

    try {
      await _appSettingsRepository.pullFromCloud();

      final doc =
          await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        _nameController.text = (data['name'] ?? '') as String;
        _ageController.text = (data['age']?.toString() ?? '');
        _heightController.text = (data['height']?.toString() ?? '');
        _weightController.text = (data['weight']?.toString() ?? '');
        _gender = (data['gender'] ?? 'male') as String;
        _goal = (data['goal'] ?? 'maintain') as String;
        _experience = (data['experienceLevel'] ?? 'beginner') as String;
        _healthAppSyncEnabled = await _appSettingsRepository.getHealthSyncEnabled();
        _popupNotifications =
            await _appSettingsRepository.getPopupNotificationsEnabled();
      }

      try {
        final settings = await Hive.openBox(_settingsBoxName);
        final local = settings.get(
          _popupKeyForUid(user.uid),
          defaultValue: _popupNotifications,
        );
        if (local is bool) {
          _popupNotifications = local;
        }

        final imagePath = (settings.get(_profileImageKeyForUid(user.uid)) as String?)?.trim();
        if (imagePath != null && imagePath.isNotEmpty) {
          _profileImagePath = imagePath;
        }
      } catch (_) {
        // ignore local settings errors
      }

      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Failed to load profile';
      });
    }
  }

  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await _appSettingsRepository.setPopupNotificationsEnabled(
        _popupNotifications,
      );
      await _appSettingsRepository.setHealthSyncEnabled(_healthAppSyncEnabled);

      try {
        final settings = await Hive.openBox(_settingsBoxName);
        await settings.put(_popupKeyForUid(user.uid), _popupNotifications);
      } catch (_) {
        // ignore
      }

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': _nameController.text.trim(),
        'age': int.tryParse(_ageController.text.trim()),
        'height': double.tryParse(_heightController.text.trim()),
        'weight': double.tryParse(_weightController.text.trim()),
        'gender': _gender,
        'goal': _goal,
        'experienceLevel': _experience,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      setState(() {
        _error = 'Failed to save profile';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        DropdownButtonFormField<T>(
          initialValue: value,
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildDashboard(ThemeController themeController) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final name = _nameController.text.trim().isEmpty
        ? 'Your Name'
        : _nameController.text.trim();
    final goalText = _capitalize(_goal.isEmpty ? 'maintain' : _goal);
    final expText = _capitalize(_experience.isEmpty ? 'beginner' : _experience);

    String statOrDash(String raw) {
      final t = raw.trim();
      return t.isEmpty ? '--' : t;
    }

    Widget statCard({
      required String value,
      required String unit,
      required IconData icon,
    }) {
      final isPlaceholder = value.trim().startsWith('--');
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isLight
                ? const Color(0xFFE2E8F0)
                : theme.dividerColor.withValues(alpha: 0.35),
          ),
          boxShadow: isLight
              ? const [
                  BoxShadow(
                    color: Color(0x0D000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    unit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isLight
                          ? const Color(0xFF64748B)
                          : theme.colorScheme.onSurface.withValues(alpha: 0.65),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontSize: 22,
                fontWeight: isPlaceholder ? FontWeight.w500 : FontWeight.w800,
                letterSpacing: isLight ? -0.6 : null,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            elevation: 0,
            backgroundColor: Colors.transparent,
            automaticallyImplyLeading: false,
            toolbarHeight: 72,
            titleSpacing: 16,
            title: Text(
              'Profile',
              style: TextStyle(
                color:
                    isLight ? const Color(0xFF0F172A) : Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: isLight ? -0.6 : null,
              ),
            ),
            actions: const [],
            flexibleSpace: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isLight
                          ? const [
                              Color(0xCCF8FAFC),
                              Color(0x00F8FAFC),
                            ]
                          : const [
                              Color(0x66121212),
                              Color(0x00000000),
                            ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
            sliver: SliverList(
              delegate: SliverChildListDelegate(
                [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Stack(
                        children: [
                          Container(
                            width: 86,
                            height: 86,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isLight
                                  ? const Color(0xFFFFFFFF)
                                  : theme.cardColor,
                              border: Border.all(
                                color: isLight
                                    ? const Color(0xFFE2E8F0)
                                    : theme.colorScheme.primary,
                                width: 2,
                              ),
                            ),
                            child: ClipOval(
                              child: Container(
                                color: isLight
                                    ? const Color(0xFFFFFFFF)
                                    : theme.cardColor,
                                child: (_profileImagePath != null &&
                                        _profileImagePath!.trim().isNotEmpty)
                                    ? Image.file(
                                        File(_profileImagePath!.trim()),
                                        fit: BoxFit.cover,
                                      )
                                    : Image.asset(
                                        'assets/img/u1.png',
                                        fit: BoxFit.cover,
                                      ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: GestureDetector(
                              onTap: _pickProfileImage,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: isLight
                                      ? const Color(0xFF64748B)
                                      : theme.colorScheme.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isLight
                                        ? const Color(0xFFE2E8F0)
                                        : Colors.black,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.edit,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isLight
                                    ? const Color(0xFF0F172A)
                                    : Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              goalText,
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isLight
                                    ? const Color(0xFFF1F5F9)
                                    : theme.cardColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isLight
                                      ? const Color(0xFFE2E8F0)
                                      : theme.dividerColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                expText.toUpperCase(),
                                style: TextStyle(
                                  color: isLight
                                      ? const Color(0xFF475569)
                                      : theme.colorScheme.onSurface
                                          .withValues(alpha: 0.7),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: statCard(
                          value: '${statOrDash(_heightController.text)}cm',
                          unit: 'Height',
                          icon: Icons.straighten,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: statCard(
                          value: '${statOrDash(_weightController.text)}kg',
                          unit: 'Weight',
                          icon: Icons.monitor_weight_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: statCard(
                          value: '${statOrDash(_ageController.text)}yo',
                          unit: 'Age',
                          icon: Icons.calendar_month,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 15,
                    ),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: theme.brightness == Brightness.light
                          ? const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Account',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _menuItem(
                          icon: Icons.person,
                          title: 'Personal Data',
                          value: 'Edit details',
                          onTap: _openPersonalData,
                        ),
                        const SizedBox(height: 10),
                        _menuItem(
                          tileKey: TourTargets.profileHealthSyncKey,
                          icon: Icons.local_activity_outlined,
                          title: 'Health App Sync',
                          hasToggle: true,
                          toggleState: _healthAppSyncEnabled,
                          onToggle: (v) async {
                            if (_toggleBusy) return;
                            if (!v) {
                              final confirmed = await _confirmDisableHealthSync();
                              if (!mounted) return;
                              if (!confirmed) return;

                              setState(() {
                                _healthAppSyncEnabled = false;
                              });
                              await _saveProfile();
                              return;
                            }

                            final proceed = await _confirmEnableHealthSyncSetup();
                            if (!mounted) return;
                            if (!proceed) return;

                            setState(() {
                              _toggleBusy = true;
                              _healthAppSyncEnabled = true;
                            });
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Connecting to Health App...'),
                                duration: Duration(seconds: 2),
                              ),
                            );

                            final granted = await _requestHealthConnectPermission();
                            if (!mounted) return;
                            if (!granted) {
                              setState(() {
                                _healthAppSyncEnabled = false;
                                _toggleBusy = false;
                              });
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Health permissions not granted. Enable access to connect.',
                                  ),
                                ),
                              );
                              await _saveProfile();
                              return;
                            }

                            setState(() {
                              _healthAppSyncEnabled = true;
                              _toggleBusy = false;
                            });
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Health App Sync is enabled.'),
                                behavior: SnackBarBehavior.floating,
                                duration: Duration(seconds: 2),
                              ),
                            );
                            await _saveProfile();
                          },
                        ),
                        const SizedBox(height: 10),
                        _menuItem(
                          icon: Icons.bar_chart,
                          title: 'Workout Progress',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const WorkoutProgressPage(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 15,
                    ),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: theme.brightness == Brightness.light
                          ? const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notification',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _menuItem(
                          icon: Icons.notifications_active_outlined,
                          title: 'Pop-up Notification',
                          hasToggle: true,
                          toggleState: _popupNotifications,
                          onToggle: (v) async {
                            if (_toggleBusy) return;
                            if (!v) {
                              setState(() {
                                _popupNotifications = false;
                              });
                              await _saveProfile();
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Pop-up notifications turned off.'),
                                  behavior: SnackBarBehavior.floating,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                              return;
                            }

                            setState(() {
                              _toggleBusy = true;
                              _popupNotifications = true;
                            });
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Enabling notifications...'),
                                duration: Duration(seconds: 2),
                              ),
                            );

                            final granted =
                                await NotificationService().requestPopupPermission();
                            if (!mounted) return;

                            if (granted != true) {
                              setState(() {
                                _popupNotifications = false;
                                _toggleBusy = false;
                              });
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Notifications permission is off. Enable it in Settings to receive pop-ups.',
                                  ),
                                ),
                              );
                              await _saveProfile();
                              return;
                            }

                            setState(() {
                              _popupNotifications = true;
                              _toggleBusy = false;
                            });
                            ScaffoldMessenger.of(context).hideCurrentSnackBar();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Pop-up notifications enabled.'),
                                behavior: SnackBarBehavior.floating,
                                duration: Duration(seconds: 2),
                              ),
                            );
                            await _saveProfile();
                          },
                        ),
                        const SizedBox(height: 10),
                        _menuItem(
                          icon: Icons.nightlight_round,
                          title: 'Dark Mode',
                          hasToggle: true,
                          toggleState: themeController.isDark,
                          onToggle: (v) {
                            themeController.setThemeMode(
                              v ? ThemeMode.dark : ThemeMode.light,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 15,
                    ),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: theme.brightness == Brightness.light
                          ? const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Other',
                          style: TextStyle(
                            color: theme.colorScheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _menuItem(
                          icon: Icons.mail_outline,
                          title: 'Contact Us',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ContactUsPage(
                                  email: '',
                                  githubUrl: '',
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        _menuItem(
                          icon: Icons.shield_outlined,
                          title: 'Privacy Policy',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PrivacyPolicyPage(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        _menuItem(
                          icon: Icons.logout,
                          title: 'Log Out',
                          destructive: true,
                          onTap: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) {
                                return AlertDialog(
                                  title: const Text('Log out'),
                                  content: const Text(
                                    'Are you sure you want to log out of your account?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(true),
                                      child: const Text('Log out'),
                                    ),
                                  ],
                                );
                              },
                            );

                            if (confirmed != true) return;
                            await FirebaseAuth.instance.signOut();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          Text(
            _error!,
            style: const TextStyle(color: Colors.redAccent),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();

    final content =
        _isLoading ? const Center(child: CircularProgressIndicator()) : _buildDashboard(themeController);

    if (!widget.showScaffold) {
      return content;
    }

    return Scaffold(body: content);
  }
}

class _PersonalDataPayload {
  final String name;
  final String age;
  final String height;
  final String weight;
  final String gender;
  final String goal;
  final String experience;

  const _PersonalDataPayload({
    required this.name,
    required this.age,
    required this.height,
    required this.weight,
    required this.gender,
    required this.goal,
    required this.experience,
  });
}

class _PersonalDataPage extends StatefulWidget {
  final String initialName;
  final String initialAge;
  final String initialHeight;
  final String initialWeight;
  final String initialGender;
  final String initialGoal;
  final String initialExperience;
  final bool isSaving;
  final String? error;
  final Future<void> Function(_PersonalDataPayload payload) onSave;

  const _PersonalDataPage({
    required this.initialName,
    required this.initialAge,
    required this.initialHeight,
    required this.initialWeight,
    required this.initialGender,
    required this.initialGoal,
    required this.initialExperience,
    required this.isSaving,
    required this.error,
    required this.onSave,
  });

  @override
  State<_PersonalDataPage> createState() => _PersonalDataPageState();
}

class _PersonalDataPageState extends State<_PersonalDataPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;

  late String _gender;
  late String _goal;
  late String _experience;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _ageController = TextEditingController(text: widget.initialAge);
    _heightController = TextEditingController(text: widget.initialHeight);
    _weightController = TextEditingController(text: widget.initialWeight);
    _gender = widget.initialGender;
    _goal = widget.initialGoal;
    _experience = widget.initialExperience;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration(ThemeData theme, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle:
          TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
      filled: true,
      fillColor: theme.cardColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide:
            BorderSide(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide:
            BorderSide(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
    );
  }

  Widget _sectionCard({
    required ThemeData theme,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: theme.colorScheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _dropdown({
    required ThemeData theme,
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      items: items,
      onChanged: onChanged,
      dropdownColor: theme.cardColor,
      decoration: _inputDecoration(theme, label),
      style: TextStyle(color: theme.colorScheme.onSurface),
      iconEnabledColor: theme.colorScheme.onSurface.withValues(alpha: 0.7),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        title: const Text('Personal Data'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.error != null) ...[
                Text(
                  widget.error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
                const SizedBox(height: 12),
              ],
              _sectionCard(
                theme: theme,
                title: 'Basic',
                children: [
                  TextField(
                    controller: _nameController,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    decoration: _inputDecoration(theme, 'Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ageController,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration(theme, 'Age'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _heightController,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration(theme, 'Height (cm)'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _weightController,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration(theme, 'Weight (kg)'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _sectionCard(
                theme: theme,
                title: 'Preferences',
                children: [
                  _dropdown(
                    theme: theme,
                    label: 'Gender',
                    value: _gender,
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('Male')),
                      DropdownMenuItem(value: 'female', child: Text('Female')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      setState(() => _gender = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  _dropdown(
                    theme: theme,
                    label: 'Goal',
                    value: _goal,
                    items: const [
                      DropdownMenuItem(value: 'lose', child: Text('Lose fat')),
                      DropdownMenuItem(value: 'gain', child: Text('Gain muscle')),
                      DropdownMenuItem(value: 'maintain', child: Text('Maintain')),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      setState(() => _goal = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  _dropdown(
                    theme: theme,
                    label: 'Experience level',
                    value: _experience,
                    items: const [
                      DropdownMenuItem(
                        value: 'beginner',
                        child: Text('Beginner'),
                      ),
                      DropdownMenuItem(
                        value: 'intermediate',
                        child: Text('Intermediate'),
                      ),
                      DropdownMenuItem(
                        value: 'advanced',
                        child: Text('Advanced'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      setState(() => _experience = val);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: widget.isSaving
                      ? null
                      : () async {
                          await widget.onSave(
                            _PersonalDataPayload(
                              name: _nameController.text.trim(),
                              age: _ageController.text.trim(),
                              height: _heightController.text.trim(),
                              weight: _weightController.text.trim(),
                              gender: _gender,
                              goal: _goal,
                              experience: _experience,
                            ),
                          );
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                        },
                  child: widget.isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'Save',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
