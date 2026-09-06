import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gym_app/tools/exercise_firestore_seeder.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // ignore
  }

  await Firebase.initializeApp();

  runApp(const _SeedApp());
}

class _SeedApp extends StatefulWidget {
  const _SeedApp();

  @override
  State<_SeedApp> createState() => _SeedAppState();
}

class _SeedAppState extends State<_SeedApp> {
  String _status = 'Starting...';
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future(() async {
      setState(() {
        _status = 'Seeding exercises to Firestore...';
      });

      try {
        final email = (dotenv.env['SEED_EMAIL'] ?? '').trim();
        final password = (dotenv.env['SEED_PASSWORD'] ?? '').trim();
        if (email.isEmpty || password.isEmpty) {
          throw Exception(
            'Missing SEED_EMAIL / SEED_PASSWORD in .env. Create a Firebase Auth user and put its credentials in .env to seed Firestore.',
          );
        }

        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        await ExerciseFirestoreSeeder().seed();
        if (!mounted) return;
        setState(() {
          _status = 'Done. Firestore exercise_pages have been seeded.';
          _done = true;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _status = 'FAILED: $e';
          _done = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(title: const Text('Seed Exercises')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_status),
              const SizedBox(height: 16),
              if (!_done) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
