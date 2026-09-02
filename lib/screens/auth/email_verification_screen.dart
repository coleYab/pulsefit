import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String? email;

  const EmailVerificationScreen({super.key, this.email});

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  Timer? _timer;
  bool _isVerified = false;
  bool _hasWaitingAnim = false;
  bool _hasSuccessAnim = false;
  bool _sending = false;
  String? _error;

  static const String _waitingAsset =
      'assets/animations/waiting_character.json';
  static const String _successAsset = 'assets/animations/success_check.json';

  @override
  void initState() {
    super.initState();

    _initAssets();
    _startPolling();
  }

  Future<void> _initAssets() async {
    final waiting = await _assetExists(_waitingAsset);
    final success = await _assetExists(_successAsset);

    if (!mounted) return;
    setState(() {
      _hasWaitingAnim = waiting;
      _hasSuccessAnim = success;
    });
  }

  Future<bool> _assetExists(String path) async {
    try {
      await rootBundle.load(path);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        await FirebaseAuth.instance.currentUser?.reload();
      } catch (_) {
        return;
      }

      final verified = FirebaseAuth.instance.currentUser?.emailVerified == true;
      if (verified && !_isVerified) {
        _timer?.cancel();
        if (!mounted) return;

        setState(() {
          _isVerified = true;
        });

        Future.delayed(const Duration(milliseconds: 1500), () {
          if (!mounted) return;
          context.go('/home');
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _manualRefresh() async {
    setState(() => _error = null);

    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (_) {
      return;
    }

    if (!mounted) return;

    final verified = FirebaseAuth.instance.currentUser?.emailVerified == true;
    if (verified) {
      _timer?.cancel();
      setState(() {
        _isVerified = true;
      });
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      context.go('/home');
    }
  }

  Future<void> _resendEmail() async {
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() => _error = 'No signed in user');
        return;
      }
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Failed to send verification email');
    } catch (_) {
      setState(() => _error = 'Failed to send verification email');
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.email ?? FirebaseAuth.instance.currentUser?.email;

    final headline = _isVerified ? "You're in. Let's work." : 'Just checking the list...';
    final subtext = _isVerified
        ? 'Preparing your dashboard.'
        : (email == null || email.isEmpty
            ? 'We sent a link to your email. Tap it to start training.'
            : 'We sent a link to $email. Tap it to start training.');

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const SizedBox(height: 24),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 220,
                        height: 220,
                        child: _buildAnimation(),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        headline,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtext,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF9E9E9E),
                          fontSize: 14,
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ],
                      const SizedBox(height: 24),
                      if (!_isVerified)
                        TextButton(
                          onPressed: _sending ? null : _resendEmail,
                          child: Text(
                            _sending ? 'Sending...' : 'Resend email',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (!_isVerified)
                TextButton(
                  onPressed: _manualRefresh,
                  child: const Text('I verified it'),
                ),
              if (!_isVerified)
                TextButton(
                  onPressed: _signOut,
                  child: const Text('Sign out'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimation() {
    if (_isVerified) {
      if (_hasSuccessAnim) {
        return Lottie.asset(
          _successAsset,
          repeat: false,
        );
      }

      return const Center(
        child: Icon(
          Icons.check_circle,
          color: Colors.greenAccent,
          size: 96,
        ),
      );
    }

    if (_hasWaitingAnim) {
      return Lottie.asset(
        _waitingAsset,
        repeat: true,
      );
    }

    return const Center(
      child: CircularProgressIndicator(),
    );
  }
}
