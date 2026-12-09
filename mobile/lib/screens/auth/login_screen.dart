import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _auth = AuthService();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  bool _isRegister = false;
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final username = _username.text.trim().toLowerCase();
    if (!AuthService.usernamePattern.hasMatch(username)) {
      setState(() => _error =
          'Kullanıcı adı 3-20 karakter olmalı; sadece küçük harf (a-z), rakam, . ve _ kullanılabilir.');
      return;
    }
    if (_isRegister && _password.text != _password2.text) {
      setState(() => _error = 'Şifreler aynı değil.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isRegister) {
        await _auth.register(username, _password.text);
      } else {
        await _auth.signIn(username, _password.text);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _trError(e.code));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _trError(String code) => switch (code) {
        'invalid-email' => 'Kullanıcı adı geçersiz.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' =>
          'Kullanıcı adı veya şifre hatalı.',
        'email-already-in-use' => 'Bu kullanıcı adı alınmış, başka bir tane dene.',
        'weak-password' => 'Şifre en az 6 karakter olmalı.',
        _ => 'Bir hata oluştu ($code).',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.checkroom_rounded,
                    size: 72, color: AppColors.blushDark),
                const SizedBox(height: 8),
                const Text('Kombin',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink)),
                const SizedBox(height: 32),
                TextField(
                  controller: _username,
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: [
                    // Yazarken otomatik küçük harfe çevir, izin verilmeyenleri alma
                    TextInputFormatter.withFunction((oldV, newV) =>
                        newV.copyWith(text: newV.text.toLowerCase())),
                    FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9._]')),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Kullanıcı adı',
                    prefixText: '@',
                    helperText: _isRegister
                        ? 'Sadece küçük harf, rakam, . ve _ (ör. zeynep.kurt)'
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Şifre')),
                if (_isRegister) ...[
                  const SizedBox(height: 12),
                  TextField(
                      controller: _password2,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'Şifre (tekrar)')),
                ],
                const SizedBox(height: 20),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_isRegister ? 'Kayıt ol' : 'Giriş yap'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _isRegister = !_isRegister;
                    _error = null;
                  }),
                  child: Text(_isRegister
                      ? 'Hesabın var mı? Giriş yap'
                      : 'Hesabın yok mu? Kayıt ol'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
