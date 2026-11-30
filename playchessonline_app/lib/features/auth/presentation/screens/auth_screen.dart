import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../domain/usecases/auth_usecases.dart';
import '../bloc/auth_bloc.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  final _identifierCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final bloc = context.read<AuthBloc>();
    if (_isRegister) {
      bloc.add(AuthRegisterSubmitted(
        username: _identifierCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
      ));
    } else {
      bloc.add(AuthLoginSubmitted(
        identifier: _identifierCtrl.text.trim(),
        password: _passwordCtrl.text,
      ));
    }
  }

  Future<void> _showPasswordResetDialog() async {
    final emailCtrl = TextEditingController();
    final tokenCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final repo = context.read<AuthBloc>().repository;
    final requestReset = RequestPasswordResetUseCase(repo);
    final confirmReset = ConfirmPasswordResetUseCase(repo);
    String? info;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: ChessColors.panel,
          title: const Text('Reset Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Account Email'),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    final res = await requestReset(emailCtrl.text);
                    setModalState(() {
                      switch (res) {
                        case Success<String?>(value: final token):
                          if (token != null) tokenCtrl.text = token;
                          info = 'Reset token generated.';
                        case Err<String?>(failure: final f):
                          info = f.message;
                      }
                    });
                  },
                  child: const Text('Request Reset Token'),
                ),
              ),
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(labelText: 'Reset Token'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: newPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New Password (6+ chars)'),
              ),
              if (info != null) ...[
                const SizedBox(height: 8),
                Text(info!, style: const TextStyle(fontSize: 12, color: ChessColors.green)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ElevatedButton(
              onPressed: () async {
                final res = await confirmReset(
                  token: tokenCtrl.text,
                  newPassword: newPassCtrl.text,
                );
                switch (res) {
                  case Success<void>():
                    if (ctx.mounted) Navigator.pop(ctx);
                  case Err<void>(failure: final f):
                    setModalState(() => info = f.message);
                }
              },
              child: const Text('Confirm Reset'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final bloc = context.read<AuthBloc>();

        return Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: ChessColors.panel,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: ChessColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '♚ PlayChessOnline',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Play, Solve Puzzles & Analyze Games',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ChessColors.textMuted),
                      ),
                      const SizedBox(height: 24),
                      if (state.errorMessage != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: ChessColors.danger.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: ChessColors.danger),
                          ),
                          child: Text(
                            state.errorMessage!,
                            style: const TextStyle(color: ChessColors.danger),
                          ),
                        ),
                      TextField(
                        controller: _identifierCtrl,
                        decoration: InputDecoration(
                          labelText: _isRegister ? 'Username' : 'Username or Email',
                        ),
                      ),
                      if (_isRegister) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _emailCtrl,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'Password'),
                      ),
                      if (!_isRegister)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _showPasswordResetDialog,
                            child: const Text('Forgot password?', style: TextStyle(fontSize: 12)),
                          ),
                        )
                      else
                        const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: state.isLoading ? null : _submit,
                        child: Text(
                          state.isLoading
                              ? 'Please wait...'
                              : (_isRegister ? 'Create Account' : 'Sign In'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: state.isLoading
                            ? null
                            : () => bloc.add(const AuthGoogleSignInRequested()),
                        icon: const Icon(Icons.g_mobiledata, size: 24, color: Colors.white),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: ChessColors.green),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        label: const Text(
                          'Continue with Google (Firebase)',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: state.isLoading
                            ? null
                            : () => bloc.add(const AuthGuestRequested()),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: ChessColors.border),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Play as Guest', style: TextStyle(color: Colors.white)),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => setState(() => _isRegister = !_isRegister),
                        child: Text(
                          _isRegister
                              ? 'Already have an account? Sign In'
                              : 'New here? Create a free account',
                          style: const TextStyle(color: ChessColors.green),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
