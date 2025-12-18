import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'LoginScreen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const Color _iconBlue = Color(0xFF4E7BFF);
  static const double _radius = 20;

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscure = true;

  InputDecoration _inputDec({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      floatingLabelStyle: const TextStyle(color: _accent),
      prefixIcon: Icon(icon, color: _iconBlue),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_radius),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_radius),
        borderSide: const BorderSide(color: _accent, width: 1.4),
      ),
    );
  }

  String _friendlyError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return '此帳號已註冊，請改用其他 Email。';
      case 'invalid-email':
        return 'Email 格式不正確，請重新輸入。';
      case 'operation-not-allowed':
        return '此登入方式未啟用（請在 Firebase Console 開啟 Email/Password）。';
      case 'weak-password':
        return '密碼太簡單，請至少 6 碼以上。';
      default:
        return e.message ?? '註冊失敗，請稍後再試。';
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final user = credential.user;
      if (user == null) {
        throw FirebaseAuthException(
            code: 'unknown', message: '建立帳號失敗，請稍後再試');
      }

      await user.sendEmailVerification();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'email': _emailController.text.trim(),
        'createdAt': Timestamp.now(),
      }, SetOptions(merge: true));


      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('user')
          .add({
        'message': '這裡可以儲存使用者詳細資料或偏好設定',
        'createdAt': Timestamp.now(),
      });

      await FirebaseAuth.instance.signOut();

      if (!mounted) return;


      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('註冊成功'),
          content: const Text('我們已寄出驗證信到你的信箱，請完成驗證後再回來登入。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('知道了'),
            ),
          ],
        ),
      );

      Navigator.of(context).pop();

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(e))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('註冊發生例外，請稍後再試')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(_radius),
                    border: Border.all(color: _cardBorder),
                    boxShadow: const [
                      BoxShadow(
                        blurRadius: 12,
                        spreadRadius: 0,
                        offset: Offset(0, 6),
                        color: Color(0x1A000000),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        const Text(
                          '建立帳號',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF222A41),
                          ),
                        ),
                        const SizedBox(height: 24),

                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return '請輸入 Email';
                            if (!v.contains('@') || !v.contains('.')) {
                              return 'Email 格式不正確';
                            }
                            return null;
                          },
                          decoration: _inputDec(
                            label: '電子信箱',
                            icon: Icons.mail_outline,
                          ),
                        ),
                        const SizedBox(height: 14),

                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return '請輸入密碼';
                            if (v.trim().length < 6) return '至少 6 碼以上';
                            return null;
                          },
                          decoration: _inputDec(
                            label: '密碼',
                            icon: Icons.lock_outline,
                          ).copyWith(
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure ? Icons.visibility_off : Icons.visibility,
                                color: _iconBlue,
                              ),
                            ),
                          ),
                          onFieldSubmitted: (_) => _register(),
                        ),

                        const SizedBox(height: 22),

                        _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _register,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _accent,
                                    foregroundColor: Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 16),
                                    shape: const StadiumBorder(),
                                    elevation: 0,
                                  ),
                                  child: const Text(
                                    '註冊',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),

                        const SizedBox(height: 12),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('已經有帳號了嗎？'),
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text(
                                '返回登入',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}