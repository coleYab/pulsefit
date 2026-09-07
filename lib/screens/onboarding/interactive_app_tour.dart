import 'dart:async';

import 'package:flutter/material.dart';

class InteractiveTourStep {
  final GlobalKey targetKey;
  final String title;
  final String description;
  final Future<void> Function()? beforeStep;

  const InteractiveTourStep({
    required this.targetKey,
    required this.title,
    required this.description,
    this.beforeStep,
  });
}

class InteractiveAppTour extends StatefulWidget {
  final List<InteractiveTourStep> steps;
  final VoidCallback onFinish;

  const InteractiveAppTour({
    super.key,
    required this.steps,
    required this.onFinish,
  });

  @override
  State<InteractiveAppTour> createState() => _InteractiveAppTourState();
}

class _InteractiveAppTourState extends State<InteractiveAppTour> {
  int _index = 0;
  Rect? _targetRect;
  bool _loadingStep = true;

  @override
  void initState() {
    super.initState();
    _prepareStep();
  }

  Future<void> _prepareStep() async {
    if (!mounted) return;
    setState(() {
      _loadingStep = true;
    });

    final step = widget.steps[_index];
    if (step.beforeStep != null) {
      await step.beforeStep!.call();
    }

    Rect? rect;
    for (int i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 90));
      rect = _rectForKey(step.targetKey);
      if (rect != null) break;
    }

    if (!mounted) return;
    setState(() {
      _targetRect = rect;
      _loadingStep = false;
    });
  }

  Rect? _rectForKey(GlobalKey key) {
    final context = key.currentContext;
    if (context == null) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final topLeft = renderObject.localToGlobal(Offset.zero);
    return topLeft & renderObject.size;
  }

  Future<void> _next() async {
    if (_index >= widget.steps.length - 1) {
      widget.onFinish();
      return;
    }
    setState(() {
      _index += 1;
    });
    await _prepareStep();
  }

  Future<void> _back() async {
    if (_index == 0) return;
    setState(() {
      _index -= 1;
    });
    await _prepareStep();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final screen = MediaQuery.of(context).size;

    final rect = _targetRect;
    final bool hasTarget = rect != null;
    const double cardHeight = 170;

    double top = screen.height - cardHeight - 24;
    if (hasTarget) {
      final showBelow = rect.bottom + cardHeight + 20 < screen.height;
      top = showBelow ? rect.bottom + 12 : rect.top - cardHeight - 12;
      top = top.clamp(12.0, screen.height - cardHeight - 12);
    }

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: true,
              child: CustomPaint(
                painter: _SpotlightPainter(
                  targetRect: rect?.inflate(8),
                ),
              ),
            ),
          ),
          if (hasTarget)
            Positioned(
              left: rect.left - 4,
              top: rect.top - 4,
              width: rect.width + 8,
              height: rect.height + 8,
              child: IgnorePointer(
                ignoring: true,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF35C7FF),
                      width: 2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x6635C7FF),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            top: top,
            child: Material(
              color: const Color(0xFF121212),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white24),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Step ${_index + 1}/${widget.steps.length}',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: widget.onFinish,
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                    Text(
                      step.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.description,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                    if (_loadingStep) ...[
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(minHeight: 2),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: _index == 0 ? null : _back,
                          child: const Text('Back'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _loadingStep ? null : _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF35C7FF),
                            foregroundColor: Colors.black,
                          ),
                          child: Text(
                            _index == widget.steps.length - 1 ? 'Finish' : 'Next',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? targetRect;

  const _SpotlightPainter({required this.targetRect});

  @override
  void paint(Canvas canvas, Size size) {
    final overlayPath = Path()..addRect(Offset.zero & size);
    if (targetRect != null) {
      overlayPath.addRRect(
        RRect.fromRectAndRadius(targetRect!, const Radius.circular(14)),
      );
      overlayPath.fillType = PathFillType.evenOdd;
    }
    canvas.drawPath(
      overlayPath,
      Paint()..color = const Color(0xCC000000),
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect;
  }
}
