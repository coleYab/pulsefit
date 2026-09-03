import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gym_app/data/exercise_model.dart';

class ExerciseDetailPage extends StatelessWidget {
  final Exercise exercise;

  const ExerciseDetailPage({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) {
    final apiKey = dotenv.env['RAPIDAPI_KEY'] ?? '';
    final host = dotenv.env['RAPIDAPI_HOST'] ?? 'exercisedb.p.rapidapi.com';
    final imageUrl = exercise.rapidApiImageUrl(resolution: 180);

    final hasCreds = apiKey.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(exercise.displayName),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 220,
                    child: !hasCreds
                        ? const Icon(
                            Icons.fitness_center,
                            size: 64,
                            color: Color(0xFF9E9E9E),
                          )
                        : CachedNetworkImage(
                            imageUrl: imageUrl,
                            httpHeaders: {
                              'X-RapidAPI-Key': apiKey,
                              'X-RapidAPI-Host': host,
                            },
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const SizedBox(
                              height: 48,
                              width: 48,
                              child: Center(
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                            errorWidget: (context, url, error) {
                              return const Icon(
                                Icons.fitness_center,
                                size: 64,
                                color: Color(0xFF9E9E9E),
                              );
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                '${exercise.displayTarget} • ${exercise.displayEquipment}',
                style: const TextStyle(
                  color: Color(0xFF9E9E9E),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Instructions',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              if (exercise.instructions.isEmpty)
                const Text(
                  'No instructions available for this exercise.',
                  style: TextStyle(color: Color(0xFF9E9E9E)),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < exercise.instructions.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Text(
                          '${i + 1}. ${exercise.instructions[i]}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              if (exercise.secondaryMuscles.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Secondary muscles',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: exercise.secondaryMuscles
                      .map((m) => Chip(
                            label: Text(m),
                          ))
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
