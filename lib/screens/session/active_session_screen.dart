import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gym_app/data/exercise_model.dart' as catalog;
import 'package:gym_app/data/exercise_repository.dart';
import 'package:gym_app/data/workout_data.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/pages/session_summary_page.dart';
import 'package:provider/provider.dart';

class _ActiveSessionGifUrlCache {
  static final Map<String, String> _urlByExerciseId = {};
  static final Map<String, Future<String>> _inFlightByExerciseId = {};

  static String? getCached(String exerciseId) => _urlByExerciseId[exerciseId];

  static Future<String> getOrResolve({
    required catalog.Exercise exercise,
    int resolution = 360,
  }) {
    final id = exercise.id;
    final cached = _urlByExerciseId[id];

    // Prefer the RapidAPI image proxy when credentials exist.
    // This matches the behavior used elsewhere (e.g. exercise detail) and is
    // more reliable than direct ExerciseDB GIF hosts (often HTTP-only).
    final apiKey = dotenv.env['RAPIDAPI_KEY'] ?? '';
    final normalizedNow = apiKey.trim().isNotEmpty
        ? exercise.rapidApiImageUrl(resolution: resolution)
        : exercise.safeGifUrl.trim();

    if (cached != null && cached.trim().isNotEmpty) {
      // If the normalization logic changed (or we previously cached a bad URL),
      // prefer the newly computed URL.
      if (normalizedNow.isNotEmpty && cached.trim() != normalizedNow) {
        _urlByExerciseId[id] = normalizedNow;
        return Future.value(normalizedNow);
      }
      return Future.value(cached);
    }

    final inflight = _inFlightByExerciseId[id];
    if (inflight != null) return inflight;

    final future = Future<String>(() {
      if (normalizedNow.isNotEmpty) return normalizedNow;
      return '';
    });

    _inFlightByExerciseId[id] = future;
    future.then((url) {
      _urlByExerciseId[id] = url;
    }).whenComplete(() {
      _inFlightByExerciseId.remove(id);
    });

    return future;
  }

  static void evict(String exerciseId) {
    _urlByExerciseId.remove(exerciseId);
    _inFlightByExerciseId.remove(exerciseId);
  }
}

class ActiveSessionScreen extends StatefulWidget {
  final String workoutName;
  final DateTime? sessionDate;

  const ActiveSessionScreen({
    super.key,
    required this.workoutName,
    this.sessionDate,
  });

  @override
  State<ActiveSessionScreen> createState() => _ActiveSessionScreenState();
}

class _ActiveSessionScreenState extends State<ActiveSessionScreen>
    with TickerProviderStateMixin {
  Timer? _sessionTimer;
  int _sessionSeconds = 0;

  Timer? _restTimer;
  int _restSecondsRemaining = 0;
  int _restPresetSeconds = 90;

  final PageController _pageController = PageController();
  int _currentIndex = 0;

  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  List<catalog.Exercise> _exerciseCatalog = const [];

  final Map<String, List<_SetRowState>> _setRowsByExerciseId = {};

  final Map<String, TextEditingController> _distanceControllerByExerciseId =
      {};
  final Map<String, TextEditingController> _durationControllerByExerciseId =
      {};

  bool _isRestTimerVisible = false;

  @override
  void initState() {
    super.initState();
    _startSessionTimer();
    _exerciseRepository.loadExercises().then((value) {
      if (!mounted) return;
      setState(() {
        _exerciseCatalog = value;
      });
    }).catchError((_) {
      if (!mounted) return;
      setState(() {
        _exerciseCatalog = <catalog.Exercise>[];
      });
    });
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _restTimer?.cancel();
    _pageController.dispose();
    for (final rows in _setRowsByExerciseId.values) {
      for (final row in rows) {
        row.weightController.dispose();
        row.repsController.dispose();
      }
    }
    for (final c in _distanceControllerByExerciseId.values) {
      c.dispose();
    }
    for (final c in _durationControllerByExerciseId.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _startSessionTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _sessionSeconds++;
      });
    });
  }

  void _startRestTimer({int seconds = 90}) {
    _restTimer?.cancel();
    setState(() {
      _restSecondsRemaining = seconds;
      _isRestTimerVisible = true;
    });

    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_restSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _restSecondsRemaining = 0;
        });
        Future.delayed(const Duration(milliseconds: 400), () {
          if (!mounted) return;
          setState(() {
            _isRestTimerVisible = false;
          });
        });
      } else {
        setState(() {
          _restSecondsRemaining--;
        });
      }
    });
  }

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatPresetLabel(int seconds) {
    if (seconds % 60 == 0) {
      return '${seconds ~/ 60}m';
    }
    final minutes = seconds ~/ 60;
    final rem = seconds % 60;
    return '$minutes:${rem.toString().padLeft(2, '0')}';
  }

  catalog.Exercise? _findCatalogExerciseByName(String name) {
    final needle = name.trim().toLowerCase();
    if (needle.isEmpty) return null;

    Set<String> tokenize(String input) {
      return input
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((t) => t.isNotEmpty)
          .toSet();
    }

    for (final ex in _exerciseCatalog) {
      final candidate = ex.displayName.trim().toLowerCase();
      if (candidate == needle) return ex;
    }

    for (final ex in _exerciseCatalog) {
      final candidate = ex.displayName.trim().toLowerCase();
      if (candidate.contains(needle) || needle.contains(candidate)) {
        return ex;
      }
    }

    final needleTokens = tokenize(needle);
    if (needleTokens.isEmpty) return null;

    catalog.Exercise? best;
    double bestScore = 0;

    for (final ex in _exerciseCatalog) {
      final candidateTokens = tokenize(ex.displayName);
      if (candidateTokens.isEmpty) continue;

      final common = needleTokens.intersection(candidateTokens).length;
      if (common == 0) continue;

      // Prefer candidates that cover most of their own tokens and most
      // of the query tokens (helps with noisy names from old sessions).
      final coverageCandidate = common / candidateTokens.length;
      final coverageNeedle = common / needleTokens.length;
      final score = (coverageCandidate * 0.7) + (coverageNeedle * 0.3);

      if (score > bestScore) {
        bestScore = score;
        best = ex;
      }
    }

    // Guard against weak accidental matches.
    if (bestScore >= 0.45) {
      return best;
    }
    return null;
  }

  bool _looksLikeExerciseDbId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(r'^\d+$').hasMatch(trimmed);
  }

  catalog.Exercise? _findCatalogExercise(Exercise exercise) {
    final workoutExerciseId = exercise.id.trim();
    if (workoutExerciseId.isNotEmpty) {
      for (final ex in _exerciseCatalog) {
        if (ex.id.trim() == workoutExerciseId) {
          return ex;
        }
      }
    }
    return _findCatalogExerciseByName(exercise.name);
  }

  bool _isCardioExercise(Exercise exercise) {
    if (exercise.distanceKm.trim().isNotEmpty) return true;
    if (exercise.durationMinutes.trim().isNotEmpty) return true;

    final catalogEx = _findCatalogExercise(exercise);
    if (catalogEx == null) return false;

    final parts = <String>[
      catalogEx.bodyPart,
      catalogEx.target,
      catalogEx.targetMuscle,
      catalogEx.equipment,
      catalogEx.name,
    ].map((e) => e.toLowerCase()).join(' ');

    return parts.contains('cardio') ||
        parts.contains('aerobic') ||
        parts.contains('run') ||
        parts.contains('treadmill') ||
        parts.contains('bike') ||
        parts.contains('cycling') ||
        parts.contains('rower') ||
        parts.contains('jump rope');
  }

  TextEditingController _distanceControllerFor(Exercise exercise) {
    return _distanceControllerByExerciseId.putIfAbsent(
      exercise.id,
      () => TextEditingController(text: exercise.distanceKm.trim()),
    );
  }

  TextEditingController _durationControllerFor(Exercise exercise) {
    return _durationControllerByExerciseId.putIfAbsent(
      exercise.id,
      () => TextEditingController(text: exercise.durationMinutes.trim()),
    );
  }

  void _goToNextExercise({required int totalExercises}) {
    if (_currentIndex >= totalExercises - 1) return;
    _pageController.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  List<_SetRowState> _getOrCreateSetRows(Exercise exercise) {
    final existing = _setRowsByExerciseId[exercise.id];
    if (existing != null) return existing;

    final targetSets = int.tryParse(exercise.sets.trim()) ?? 1;
    final initialCount = targetSets < 1 ? 1 : targetSets;

    final rows = List<_SetRowState>.generate(initialCount, (_) {
      return _SetRowState(
        weightController: TextEditingController(text: exercise.weight.trim()),
        repsController: TextEditingController(text: exercise.reps.trim()),
      );
    });
    _setRowsByExerciseId[exercise.id] = rows;
    return rows;
  }

  void _applyLoggedSetsToWorkout(WorkoutData workoutData, Exercise exercise) {
    final rows = _setRowsByExerciseId[exercise.id];
    if (rows == null || rows.isEmpty) return;

    final last = rows.last;

    final setsCount = rows.length;

    workoutData.updateExercise(
      widget.workoutName,
      exercise.name,
      exercise.name,
      last.weightController.text.trim(),
      last.repsController.text.trim(),
      setsCount.toString(),
      distanceKm: exercise.distanceKm,
      durationMinutes: exercise.durationMinutes,
    );
  }

  void _addSetRow(Exercise exercise) {
    final rows = _getOrCreateSetRows(exercise);
    final seedWeight = rows.isNotEmpty ? rows.last.weightController.text : '';
    final seedReps = rows.isNotEmpty ? rows.last.repsController.text : '';

    setState(() {
      rows.add(
        _SetRowState(
          weightController: TextEditingController(text: seedWeight),
          repsController: TextEditingController(text: seedReps),
        ),
      );
    });

    final workoutData = context.read<WorkoutData>();
    _applyLoggedSetsToWorkout(workoutData, exercise);
  }

  void _removeSetRow({
    required WorkoutData workoutData,
    required Exercise exercise,
    required int rowIndex,
  }) {
    final rows = _setRowsByExerciseId[exercise.id];
    if (rows == null || rows.isEmpty) return;
    if (rows.length <= 1) return;

    final removed = rows.removeAt(rowIndex);
    removed.weightController.dispose();
    removed.repsController.dispose();

    setState(() {});
    _applyLoggedSetsToWorkout(workoutData, exercise);
  }

  Widget _exercisePreview(BuildContext context, Exercise exercise) {
    final theme = Theme.of(context);
    final catalogEx = _findCatalogExercise(exercise);
    final containerColor = theme.colorScheme.surfaceContainerHighest;

    if (catalogEx == null) {
      if (_looksLikeExerciseDbId(exercise.id)) {
        return FutureBuilder<catalog.Exercise>(
          future: _exerciseRepository.getExerciseDetailsById(exercise.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                height: 240,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: containerColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }

            final fetched = snapshot.data;
            if (fetched == null) {
              return Container(
                height: 240,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: containerColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Center(
                  child: Icon(
                    Icons.fitness_center,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    size: 38,
                  ),
                ),
              );
            }

            return FutureBuilder<String>(
              future: _ActiveSessionGifUrlCache.getOrResolve(exercise: fetched),
              builder: (context, gifSnap) {
                if (gifSnap.connectionState == ConnectionState.waiting) {
                  return Container(
                    height: 240,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: containerColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }

                final url = (gifSnap.data ?? '').trim();
                if (url.isEmpty) {
                  return Container(
                    height: 240,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: containerColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.fitness_center,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        size: 38,
                      ),
                    ),
                  );
                }

                final apiKey = dotenv.env['RAPIDAPI_KEY'] ?? '';
                final host = dotenv.env['RAPIDAPI_HOST'] ?? 'exercisedb.p.rapidapi.com';

                return ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: 240,
                    httpHeaders: {
                      'X-RapidAPI-Key': apiKey,
                      'X-RapidAPI-Host': host,
                    },
                    placeholder: (context, _) => Container(
                      height: 240,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: containerColor,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Center(
                        child: SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                    errorWidget: (context, _, __) => Container(
                      height: 240,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: containerColor,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.fitness_center,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                          size: 38,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      }

      return Container(
        height: 240,
        width: double.infinity,
        decoration: BoxDecoration(
          color: containerColor,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: Icon(
            Icons.fitness_center,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            size: 38,
          ),
        ),
      );
    }

    return FutureBuilder<String>(
      future: _ActiveSessionGifUrlCache.getOrResolve(exercise: catalogEx),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            height: 240,
            width: double.infinity,
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final url = (snapshot.data ?? '').trim();
        if (url.isEmpty) {
          return Container(
            height: 240,
            width: double.infinity,
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: Icon(
                Icons.fitness_center,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                size: 38,
              ),
            ),
          );
        }

        final apiKey = dotenv.env['RAPIDAPI_KEY'] ?? '';
        final host = dotenv.env['RAPIDAPI_HOST'] ?? 'exercisedb.p.rapidapi.com';
        final bool isRapidProxy = url.contains('exercisedb.p.rapidapi.com/image');

        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 240,
            width: double.infinity,
            child: CachedNetworkImage(
              imageUrl: url,
              httpHeaders: isRapidProxy
                  ? {
                      'X-RapidAPI-Key': apiKey,
                      'X-RapidAPI-Host': host,
                    }
                  : const {
                      'Accept': 'image/*',
                      'User-Agent': 'Mozilla/5.0',
                    },
              fit: BoxFit.cover,
              placeholder: (context, _) => Container(
                color: containerColor,
                child: const Center(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
              errorWidget: (context, _, error) {
                debugPrint('[ActiveSession] GIF failed to load: $url');
                debugPrint('[ActiveSession] GIF error: $error');
                return Container(
                  color: containerColor,
                  child: Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      size: 34,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _setsTable({
    required WorkoutData workoutData,
    required Exercise exercise,
    required bool isLastExercise,
  }) {
    final theme = Theme.of(context);
    final rows = _getOrCreateSetRows(exercise);

    Widget cellHeader(String text, {Alignment align = Alignment.centerLeft}) {
      return Align(
        alignment: align,
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: cellHeader('SET')),
                const SizedBox(width: 10),
                Expanded(child: cellHeader('KG')),
                const SizedBox(width: 10),
                Expanded(child: cellHeader('REPS')),
                const SizedBox(width: 10),
                SizedBox(
                  width: 46,
                  child: cellHeader('DONE', align: Alignment.center),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < rows.length; i++) ...[
              _setRow(
                workoutData: workoutData,
                exercise: exercise,
                isLastExercise: isLastExercise,
                rowIndex: i,
                state: rows[i],
              ),
              if (i != rows.length - 1)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Divider(
                    height: 1,
                    color: theme.dividerColor.withValues(alpha: 0.7),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _addSetRow(exercise),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add set'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _setRow({
    required WorkoutData workoutData,
    required Exercise exercise,
    required bool isLastExercise,
    required int rowIndex,
    required _SetRowState state,
  }) {
    final theme = Theme.of(context);
    final inputDecoration = InputDecoration(
      isDense: true,
      filled: true,
      fillColor: theme.colorScheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: theme.dividerColor.withValues(alpha: 0.8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: theme.dividerColor.withValues(alpha: 0.8)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    );

    return Row(
      children: [
        Expanded(
          child: Text(
            '${rowIndex + 1}',
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: state.weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: inputDecoration,
            onChanged: (_) => _applyLoggedSetsToWorkout(workoutData, exercise),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: state.repsController,
            keyboardType: TextInputType.number,
            decoration: inputDecoration,
            onChanged: (_) => _applyLoggedSetsToWorkout(workoutData, exercise),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 46,
          child: Center(
            child: Checkbox(
              value: state.isDone,
              onChanged: (v) {
                final checked = v ?? false;
                if (checked) {
                  final weightOk = state.weightController.text.trim().isNotEmpty;
                  final repsOk = state.repsController.text.trim().isNotEmpty;
                  if (!weightOk || !repsOk) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Enter KG and reps before marking done.'),
                      ),
                    );
                    return;
                  }
                }

                setState(() {
                  state.isDone = checked;
                });

                if (state.isDone) {
                  _applyLoggedSetsToWorkout(workoutData, exercise);

                  if (!isLastExercise) {
                    _startRestTimer(seconds: _restPresetSeconds);
                  }

                  final allDone = (_setRowsByExerciseId[exercise.id] ?? const [])
                      .every((r) => r.isDone);
                  if (allDone && !exercise.isCompleted) {
                    workoutData.checkOffExercise(widget.workoutName, exercise.name);
                  }
                }
              },
            ),
          ),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: 36,
          child: IconButton(
            tooltip: 'Remove set',
            iconSize: 18,
            onPressed: () => _removeSetRow(
              workoutData: workoutData,
              exercise: exercise,
              rowIndex: rowIndex,
            ),
            icon: Icon(
              Icons.remove_circle_outline,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ),
      ],
    );
  }

  Widget _restOverlay(BuildContext context) {
    final theme = Theme.of(context);
    if (!_isRestTimerVisible || _restSecondsRemaining <= 0) {
      return const SizedBox.shrink();
    }

    Widget presetButton(int seconds) {
      final selected = seconds == _restPresetSeconds;
      return SizedBox(
        height: 36,
        child: OutlinedButton(
          onPressed: () {
            setState(() {
              _restPresetSeconds = seconds;
            });
            _startRestTimer(seconds: seconds);
          },
          style: OutlinedButton.styleFrom(
            backgroundColor: selected
                ? theme.colorScheme.primary.withValues(alpha: 0.12)
                : null,
            foregroundColor:
                selected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
            side: BorderSide(
              color: selected
                  ? theme.colorScheme.primary.withValues(alpha: 0.7)
                  : theme.dividerColor.withValues(alpha: 0.8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(_formatPresetLabel(seconds)),
        ),
      );
    }

    return Positioned(
      left: 16,
      right: 16,
      bottom: 16,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 14,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Rest timer',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _formatTime(_restSecondsRemaining),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        presetButton(60),
                        const SizedBox(width: 8),
                        presetButton(90),
                        const SizedBox(width: 8),
                        presetButton(120),
                      ],
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  _restTimer?.cancel();
                  setState(() {
                    _restSecondsRemaining = 0;
                    _isRestTimerVisible = false;
                  });

                  final workoutData = this.context.read<WorkoutData>();
                  final workout = workoutData.getRelevantWorkout(widget.workoutName);
                  _goToNextExercise(totalExercises: workout.exercises.length);
                },
                child: const Text('Skip'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardioInputs({
    required WorkoutData workoutData,
    required Exercise exercise,
    required bool isLastExercise,
  }) {
    final theme = Theme.of(context);
    final distanceC = _distanceControllerFor(exercise);
    final durationC = _durationControllerFor(exercise);

    void persist() {
      workoutData.updateExercise(
        widget.workoutName,
        exercise.name,
        exercise.name,
        exercise.weight,
        exercise.reps,
        exercise.sets,
        distanceKm: distanceC.text.trim(),
        durationMinutes: durationC.text.trim(),
      );
    }

    final doneEnabled =
        distanceC.text.trim().isNotEmpty || durationC.text.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: distanceC,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Distance (km)',
                    isDense: true,
                  ),
                  onChanged: (_) {
                    setState(() {});
                    persist();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: durationC,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duration (min)',
                    isDense: true,
                  ),
                  onChanged: (_) {
                    setState(() {});
                    persist();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Mark as done',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Checkbox(
                value: exercise.isCompleted,
                onChanged: (v) {
                  final checked = v ?? false;

                  if (checked) {
                    if (!doneEnabled) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Enter distance or duration before marking done.',
                          ),
                        ),
                      );
                      return;
                    }
                  }

                  persist();

                  if (checked != exercise.isCompleted) {
                    workoutData.checkOffExercise(widget.workoutName, exercise.name);
                  }

                  if (checked && !isLastExercise) {
                    _startRestTimer(seconds: _restPresetSeconds);
                  }

                  setState(() {});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSession(BuildContext context, WorkoutData workoutData) {
    final theme = Theme.of(context);
    final workout = workoutData.getRelevantWorkout(widget.workoutName);
    final exercises = workout.exercises;

    if (_currentIndex >= exercises.length) {
      _currentIndex = exercises.isEmpty ? 0 : exercises.length - 1;
    }

    final canPrev = _currentIndex > 0;
    final canNext = _currentIndex < exercises.length - 1;

    Future<void> finish() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Finish workout?'),
            content: const Text('This will end the current session.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Finish'),
              ),
            ],
          );
        },
      );

      if (!context.mounted) return;
      if (confirmed != true) return;

      for (final ex in exercises) {
        _applyLoggedSetsToWorkout(workoutData, ex);
      }

      final session = workoutData.logSession(
        widget.workoutName,
        _sessionSeconds,
        sessionDate: widget.sessionDate,
      );

      if (!context.mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SessionSummaryPage(
            workoutName: session['workoutName'] as String? ?? widget.workoutName,
            durationSeconds: (session['durationSeconds'] as num?)?.toInt() ?? 0,
            totalVolume: (session['totalVolume'] as num?)?.toDouble() ?? 0,
            totalExercises: (session['totalExercises'] as num?)?.toInt() ?? 0,
            completedExercises:
                (session['completedExercises'] as num?)?.toInt() ?? 0,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Active Session',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              _formatTime(_sessionSeconds),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              if (exercises.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_currentIndex + 1} / ${exercises.length}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: canPrev
                            ? () {
                                _pageController.previousPage(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                              }
                            : null,
                        icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                        tooltip: 'Previous',
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: canNext
                            ? () {
                                _pageController.nextPage(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                              }
                            : null,
                        icon: const Icon(Icons.arrow_forward_ios, size: 18),
                        tooltip: 'Next',
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: exercises.isEmpty
                    ? Center(
                        child: Text(
                          'No exercises in this workout.',
                          style: theme.textTheme.bodyLarge,
                        ),
                      )
                    : PageView.builder(
                        controller: _pageController,
                        onPageChanged: (idx) {
                          setState(() {
                            _currentIndex = idx;
                          });
                        },
                        itemCount: exercises.length,
                        itemBuilder: (context, index) {
                          final ex = exercises[index];
                          _getOrCreateSetRows(ex);
                          final isLastExercise = index == exercises.length - 1;
                          final isCardio = _isCardioExercise(ex);

                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ex.name,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _exercisePreview(context, ex),
                                const SizedBox(height: 16),
                                if (isCardio)
                                  _cardioInputs(
                                    workoutData: workoutData,
                                    exercise: ex,
                                    isLastExercise: isLastExercise,
                                  )
                                else
                                  _setsTable(
                                    workoutData: workoutData,
                                    exercise: ex,
                                    isLastExercise: isLastExercise,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: _DragToFinishButton(
                  enabled: exercises.isNotEmpty,
                  onFinished: finish,
                ),
              ),
            ],
          ),
          _restOverlay(context),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<WorkoutData>(
      builder: (context, value, child) => _buildSession(context, value),
    );
  }
}

class _SetRowState {
  final TextEditingController weightController;
  final TextEditingController repsController;
  bool isDone;

  _SetRowState({
    required this.weightController,
    required this.repsController,
    bool? isDone,
  }) : isDone = isDone ?? false;
}

class _DragToFinishButton extends StatefulWidget {
  final bool enabled;
  final Future<void> Function() onFinished;

  const _DragToFinishButton({
    required this.enabled,
    required this.onFinished,
  });

  @override
  State<_DragToFinishButton> createState() => _DragToFinishButtonState();
}

class _DragToFinishButtonState extends State<_DragToFinishButton>
    with TickerProviderStateMixin {
  double _dragX = 0;
  bool _isDragging = false;
  bool _isSubmitting = false;

  void _reset() {
    setState(() {
      _dragX = 0;
      _isDragging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disabled = !widget.enabled || _isSubmitting;

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        const thumbSize = 52.0;
        final maxDrag = (trackWidth - thumbSize) <= 0
            ? 0.0
            : (trackWidth - thumbSize);
        final progress = maxDrag == 0.0
            ? 0.0
            : (_dragX / maxDrag).clamp(0.0, 1.0).toDouble();

        Future<void> complete() async {
          if (disabled) return;
          setState(() {
            _isSubmitting = true;
          });
          try {
            await widget.onFinished();
          } finally {
            if (mounted) {
              setState(() {
                _isSubmitting = false;
              });
              _reset();
            }
          }
        }

        return Container(
          height: 56,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: theme.dividerColor.withValues(alpha: 0.7),
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      disabled
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                          : theme.colorScheme.primary.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
              Center(
                child: Text(
                  _isSubmitting
                      ? 'Finishing...'
                      : (disabled ? 'Finish Workout' : 'Drag to finish workout'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: disabled
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ),
              Positioned(
                left: _dragX,
                top: 2,
                bottom: 2,
                child: GestureDetector(
                  onPanStart: disabled
                      ? null
                      : (_) {
                          setState(() {
                            _isDragging = true;
                          });
                        },
                  onPanUpdate: disabled
                      ? null
                      : (details) {
                          setState(() {
                            _dragX = (_dragX + details.delta.dx)
                                .clamp(0.0, maxDrag);
                          });
                        },
                  onPanEnd: disabled
                      ? null
                      : (_) {
                          if (_dragX >= maxDrag * 0.92) {
                            complete();
                            return;
                          }
                          _reset();
                        },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    curve: Curves.easeOut,
                    width: thumbSize,
                    decoration: BoxDecoration(
                      color: disabled
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.18)
                          : (_isDragging
                              ? theme.colorScheme.primary
                              : theme.colorScheme.primary.withValues(alpha: 0.85)),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Center(
                      child: _isSubmitting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.colorScheme.onPrimary,
                              ),
                            )
                          : Icon(
                              Icons.arrow_forward,
                              color: theme.colorScheme.onPrimary,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
