import 'package:flutter/material.dart';

class FeatureTour extends StatefulWidget {
  final VoidCallback onDone;

  const FeatureTour({super.key, required this.onDone});

  @override
  State<FeatureTour> createState() => _FeatureTourState();
}

class _FeatureTourState extends State<FeatureTour> {
  final PageController _controller = PageController();
  int _pageIndex = 0;
  bool _healthDemoConnected = false;

  static const _pageCount = 4;

  void _goNext() {
    if (_pageIndex >= _pageCount - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D12),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.fitness_center, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        'PulseFit',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: widget.onDone,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pageCount,
                onPageChanged: (index) {
                  setState(() => _pageIndex = index);
                },
                itemBuilder: (context, index) {
                  return _OnboardingPage(
                    index: index,
                    healthConnected: _healthDemoConnected,
                    onConnectHealth: () {
                      setState(() {
                        _healthDemoConnected = true;
                      });
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                children: [
                  _PageDots(current: _pageIndex, count: _pageCount),
                  const Spacer(),
                  FilledButton(
                    onPressed: _goNext,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF35C7FF),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    child: Text(
                      _pageIndex == _pageCount - 1 ? 'Get Started' : 'Next',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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

class _OnboardingPage extends StatelessWidget {
  final int index;
  final bool healthConnected;
  final VoidCallback onConnectHealth;

  const _OnboardingPage({
    required this.index,
    required this.healthConnected,
    required this.onConnectHealth,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: _buildHero(context),
          ),
          const SizedBox(height: 16),
          Expanded(
            flex: 5,
            child: _buildBody(context),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    final theme = Theme.of(context);

    switch (index) {
      case 0:
        return _HeroCard(
          gradient: const [Color(0xFF6B4CFF), Color(0xFF2D2F8F)],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome to PulseFit',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your pro-grade fitness HQ for training, tracking, and results.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const Spacer(),
              Row(
                children: const [
                  Expanded(
                    child: _MiniStatCard(
                      label: 'Workouts',
                      value: '1300+ Exercises',
                      color: Color(0xFFFFB74D),
                      icon: Icons.fitness_center,
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: _MiniStatCard(
                      label: 'Insights',
                      value: 'Smart Analytics',
                      color: Color(0xFF64B5F6),
                      icon: Icons.show_chart,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const _MiniStatCard(
                label: 'Routines',
                value: 'Build your plan',
                color: Color(0xFF81C784),
                icon: Icons.edit,
              ),
            ],
          ),
        );
      case 1:
        return _HeroCard(
          gradient: const [Color(0xFF00C6FF), Color(0xFF0072FF)],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Connect Health',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sync steps, active calories, and workouts to power your daily cards and progress trends.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    _HealthMetricRow(
                      icon: Icons.directions_walk,
                      label: 'Steps',
                      value: '8,420',
                    ),
                    SizedBox(height: 8),
                    _HealthMetricRow(
                      icon: Icons.local_fire_department,
                      label: 'Active Calories',
                      value: '520 kcal',
                    ),
                    SizedBox(height: 8),
                    _HealthMetricRow(
                      icon: Icons.timer,
                      label: 'Workout Minutes',
                      value: '44 min',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: healthConnected ? null : onConnectHealth,
                  icon: Icon(
                    healthConnected
                        ? Icons.check_circle
                        : Icons.link_rounded,
                  ),
                  label: Text(
                    healthConnected ? 'Connected' : 'Connect Health',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: Colors.white.withValues(alpha: 0.7),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case 2:
        return _HeroCard(
          gradient: const [Color(0xFFFF6FD8), Color(0xFFF9A826)],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Filters, all types',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Slice the library by equipment and muscle groups to build the perfect session fast.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _ChipBadge(label: 'Dumbbell', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Bodyweight', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Barbell', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Machines', color: Color(0xFF0D0D0D)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _ChipBadge(label: 'Chest', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Back', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Legs', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Arms', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Abs/Core', color: Color(0xFF0D0D0D)),
                  _ChipBadge(label: 'Cardio', color: Color(0xFF0D0D0D)),
                ],
              ),
              const Spacer(),
              Row(
                children: const [
                  Icon(Icons.tune, color: Colors.white70),
                  SizedBox(width: 8),
                  Text(
                    'Quick filters + deep equipment search',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        );
      case 3:
      default:
        return _HeroCard(
          gradient: const [Color(0xFF4ECDC4), Color(0xFF556270)],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'My Plan, your routine',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Go to Workout Hub > My Routines to build, schedule, and stay consistent.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const Spacer(),
              Column(
                children: const [
                  _StepTile(
                    index: '01',
                    title: 'Create routine',
                    subtitle: 'Pick exercises and sets that match your goal.',
                  ),
                  SizedBox(height: 10),
                  _StepTile(
                    index: '02',
                    title: 'Schedule it',
                    subtitle: 'Choose days and time to lock in consistency.',
                  ),
                  SizedBox(height: 10),
                  _StepTile(
                    index: '03',
                    title: 'Start training',
                    subtitle: 'Launch your session and track every rep.',
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }

  Widget _buildBody(BuildContext context) {
    switch (index) {
      case 0:
        return _BodyBlock(
          title: 'Everything in one flow',
          subtitle:
              'Log workouts, discover new exercises, and see clear progress without jumping around.',
          bullets: const [
            'Dashboard highlights daily activity',
            'Workout Hub organizes routines',
            'Analytics keeps you on track',
          ],
        );
      case 1:
        return _BodyBlock(
          title: 'Health sync made fun',
          subtitle:
              'Your activity cards light up with real-world movement and recovery signals.',
          bullets: const [
            'Steps and calories fill your Daily Activity',
            'Auto-detect workout sessions',
            'Privacy-first: you control permissions',
          ],
        );
      case 2:
        return _BodyBlock(
          title: 'Find the right move fast',
          subtitle:
              'Use filters to narrow the library in seconds and build routines that feel custom.',
          bullets: const [
            'Equipment and muscle group filters',
            'Search with quick chips and modal filters',
            'Save routines once you find your mix',
          ],
        );
      case 3:
      default:
        return _BodyBlock(
          title: 'Plan your week like a pro',
          subtitle:
              'Set a schedule so your workouts show up right when you need them.',
          bullets: const [
            'Create routines inside Workout Hub',
            'Schedule by day and time',
            'Get reminders and stay consistent',
          ],
        );
    }
  }
}

class _HeroCard extends StatelessWidget {
  final List<Color> gradient;
  final Widget child;

  const _HeroCard({required this.gradient, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _MiniStatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthMetricRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _HealthMetricRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _ChipBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _ChipBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  final String index;
  final String title;
  final String subtitle;

  const _StepTile({
    required this.index,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                index,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BodyBlock extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<String> bullets;

  const _BodyBlock({
    required this.title,
    required this.subtitle,
    required this.bullets,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 12),
        for (final bullet in bullets)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bullet,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PageDots extends StatelessWidget {
  final int current;
  final int count;

  const _PageDots({required this.current, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(count, (index) {
        final active = index == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(right: 6),
          width: active ? 20 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.white24,
            borderRadius: BorderRadius.circular(8),
          ),
        );
      }),
    );
  }
}
