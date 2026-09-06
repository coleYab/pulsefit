import 'dart:async';

import 'package:flutter/material.dart';

class ExerciseInitialDownloadScreen extends StatefulWidget {
  final int loaded;
  final int total;
  final Object? error;
  final VoidCallback onRetry;

  const ExerciseInitialDownloadScreen({
    super.key,
    required this.loaded,
    required this.total,
    required this.error,
    required this.onRetry,
  });

  @override
  State<ExerciseInitialDownloadScreen> createState() =>
      _ExerciseInitialDownloadScreenState();
}

class _ExerciseInitialDownloadScreenState
    extends State<ExerciseInitialDownloadScreen> {
  static const _tips = <String>[
    'Rest 60–90 seconds between strength sets for optimal recovery.',
    'Hydration is key. Drink water before, during, and after training.',
    'Consistency beats intensity. Stick to your plan!',
    'PulseFit works offline once your exercise library is downloaded.',
  ];

  int _tipIndex = 0;
  Timer? _tipTimer;

  @override
  void initState() {
    super.initState();
    _tipTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      setState(() {
        _tipIndex = (_tipIndex + 1) % _tips.length;
      });
    });
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final total = widget.total <= 0 ? 1500 : widget.total;
    final loaded = widget.loaded.clamp(0, total);
    final progress = total == 0 ? 0.0 : (loaded / total);

    final isDark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;

    final error = widget.error;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    width: 380,
                    height: 380,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cs.primary.withValues(alpha: isDark ? 0.10 : 0.08),
                      boxShadow: [
                        BoxShadow(
                          color:
                              cs.primary.withValues(alpha: isDark ? 0.10 : 0.14),
                          blurRadius: 120,
                          spreadRadius: 40,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          color: cs.surfaceContainerHighest,
                          border: Border.all(
                            color:
                                cs.onSurface.withValues(alpha: isDark ? 0.08 : 0.06),
                          ),
                        ),
                        child: Icon(
                          Icons.fitness_center,
                          color: cs.primary,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Setting up your Gym',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Downloading $total exercises for offline use…',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color:
                                  cs.onSurface.withValues(alpha: isDark ? 0.10 : 0.08),
                            ),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final w = constraints.maxWidth * progress;
                              return Stack(
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    curve: Curves.easeOut,
                                    width: w,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          cs.primary,
                                          cs.primary.withValues(alpha: 0.75),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: Opacity(
                                      opacity: 0.18,
                                      child: _ShimmerOverlay(
                                        enabled: error == null && progress < 1,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$loaded / $total',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: cs.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                          Text(
                            '${(progress * 100).floor()}%',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 500),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: Text(
                          '"${_tips[_tipIndex]}"',
                          key: ValueKey(_tipIndex),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurface.withValues(alpha: 0.55),
                            fontStyle: FontStyle.italic,
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 18),
                        Text(
                          'Failed to download exercises.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.error,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: widget.onRetry,
                            child: const Text('Retry'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.wifi,
                      size: 16,
                      color: (error == null && progress < 1)
                          ? Colors.green
                          : cs.onSurface.withValues(alpha: 0.4),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      (error == null && progress < 1)
                          ? 'Do not close the app'
                          : (progress >= 1 ? 'Download complete' : 'Waiting…'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.55),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShimmerOverlay extends StatefulWidget {
  final bool enabled;

  const _ShimmerOverlay({required this.enabled});

  @override
  State<_ShimmerOverlay> createState() => _ShimmerOverlayState();
}

class _ShimmerOverlayState extends State<_ShimmerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    if (widget.enabled) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _ShimmerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.enabled && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        return FractionallySizedBox(
          widthFactor: 0.35,
          alignment: Alignment(-1 + (2 * t), 0),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.white.withValues(alpha: 0.25),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
