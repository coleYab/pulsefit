import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lottie/lottie.dart';
import 'package:gym_app/widgets/auth_loading_view.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String? email;

  const EmailVerificationScreen({super.key, this.email});

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  Timer? _timer;
  Timer? _resendTimer;
  bool _isVerified = false;
  bool _finishing = false;
  bool _sending = false;
  bool _canResend = true;
  int _resendSecondsLeft = 0;
  String? _error;

  static const String _waitingAsset = 'assets/animations/waiting.json';
  static const String _dumbbellAsset = 'assets/animations/login.json';

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(_lifecycleObserver);
    _startPolling();
  }

  late final WidgetsBindingObserver _lifecycleObserver = _EmailVerifyLifecycle(
    onResumed: () async {
      if (_isVerified) return;
      await _checkOnceAndMaybeFinish();
      if (!_isVerified) {
        _startPolling();
      }
    },
  );

  Future<void> _checkOnceAndMaybeFinish() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (_) {
      return;
    }

    final verified = FirebaseAuth.instance.currentUser?.emailVerified == true;
    if (!verified || _isVerified) return;

    _timer?.cancel();
    if (!mounted) return;

    setState(() {
      _isVerified = true;
    });

    if (mounted) {
      setState(() {
        _finishing = true;
      });
    }

    try {
      await FirebaseAuth.instance.currentUser?.getIdToken(true);
    } catch (_) {
      // ignore
    }

    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    context.go('/home');
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) async {
      await _checkOnceAndMaybeFinish();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _resendTimer?.cancel();
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
    super.dispose();
  }

  Future<void> _manualRefresh() async {
    setState(() => _error = null);
    await _checkOnceAndMaybeFinish();
  }

  Future<void> _resendEmail() async {
    if (!_canResend) return;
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
        setState(() {
          _sending = false;
          _canResend = false;
          _resendSecondsLeft = 30;
        });

        _resendTimer?.cancel();
        _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) {
            t.cancel();
            return;
          }

          if (_resendSecondsLeft <= 1) {
            t.cancel();
            setState(() {
              _resendSecondsLeft = 0;
              _canResend = true;
            });
          } else {
            setState(() {
              _resendSecondsLeft -= 1;
            });
          }
        });
      }
    }
  }

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_finishing) {
      return const AuthLoadingView(
        title: "You're in.",
        subtitle: 'Opening your dashboard…',
      );
    }

    final email = widget.email ?? FirebaseAuth.instance.currentUser?.email;

    final headline = _isVerified ? "You're in." : 'Waiting for the signal...';
    final subtext = _isVerified
        ? 'Preparing your dashboard.'
        : (email == null || email.isEmpty
            ? 'We sent a link to your email. Tap it to join the club.'
            : 'We sent a link to $email. Tap it to join the club.');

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
                            _sending
                                ? 'Sending...'
                                : (_canResend
                                    ? 'Resend email'
                                    : 'Resend in ${_resendSecondsLeft}s'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (!_isVerified)
                TextButton(
                  onPressed: _manualRefresh,
                  child: const Text('I verified my email'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimation() {
    if (_isVerified) {
      return const Center(
        child: Icon(
          Icons.check_circle,
          color: Colors.greenAccent,
          size: 96,
        ),
      );
    }

    return Lottie.asset(
      _dumbbellAsset,
      repeat: true,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Lottie.asset(
          _waitingAsset,
          repeat: true,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            debugPrint('[EmailVerificationScreen] Lottie failed: $error');
            return const Center(
              child: CircularProgressIndicator(),
            );
          },
        );
      },
    );
  }
}

class _EmailVerifyLifecycle with WidgetsBindingObserver {
  final Future<void> Function() onResumed;

  _EmailVerifyLifecycle({required this.onResumed});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      onResumed();
    }
  }
}
