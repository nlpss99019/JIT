import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_application_1/HomePage.dart';
import 'package:flutter_application_1/RegisterScreen.dart';
import 'package:flutter_application_1/ResetPasswordScreen.dart';
import 'package:flutter_application_1/RegisterScreen.dart';
import 'package:flutter_application_1/ResetPasswordScreen.dart';

class LoginScreen extends StatefulWidget {
  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  DateTime? _lastSentTime;
  static const String _logoPath = 'assets/images/app_logo.png';

  Future<void> _login() async {
    setState(() => _isLoading = true);
    try {
      final UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final user = userCredential.user;

      if (user != null && !user.emailVerified) {
        final now = DateTime.now();

        if (_lastSentTime == null || now.difference(_lastSentTime!).inSeconds > 15) {
          await user.sendEmailVerification();
          _lastSentTime = now;
        }

        await _auth.signOut();

        if (!mounted) return;
        _showVerificationDialog();
      } else if (user != null && user.emailVerified) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showErrorDialogByCode(e);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showVerificationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('請完成信箱驗證'),
        content: const Text(
          '我們已寄出驗證信到你的信箱中。\n\n請點擊信件中的連結以完成驗證，再重新登入。\n\n⚠ 有時會被歸類在垃圾郵件，請一併確認！',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialogByCode(FirebaseAuthException e) {
    String message;
    final errorText = e.message?.toLowerCase() ?? '';

    if (e.code == 'user-not-found' || errorText.contains('no user record')) {
      message = '此帳號尚未註冊，請確認信箱是否正確。';
    } else if (e.code == 'wrong-password') {
      message = '密碼錯誤，請重新輸入。';
    } else if (e.code == 'invalid-email') {
      message = '信箱格式錯誤，請檢查輸入內容。';
    } else if (e.code == 'invalid-credential') {
      if (errorText.contains('no user record')) {
        message = '此帳號尚未註冊，請確認信箱是否正確。';
      } else {
        message = '帳號或密碼錯誤，請確認後再試。';
      }
    } else if (e.code == 'too-many-requests') {
      message = '登入嘗試次數過多，請稍後再試。';
    } else {
      message = '登入失敗：${e.message ?? "未知錯誤"}';
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('登入錯誤'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('關閉'),
          ),
        ],
      ),
    );
  }

  void _goToRegisterPage() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => RegisterScreen()),
    );
  }

  void _goToResetPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ResetPasswordScreen()),
    );
  }

  static const Color _bgTop = Color(0xFFE8EEF6);
  static const Color _bgBottom = Color(0xFFF9FAFB);
  static const Color _cardBorder = Color(0xFFE1E8F5);
  static const Color _accent = Color(0xFF3B82F6);
  static const Color _iconBlue = Color(0xFF4E7BFF);
  static const double _radius = 20;

  InputDecoration _inputDec({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _iconBlue),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _accent, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('登入'),
        backgroundColor: _bgTop,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 520),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_radius),
                  border: Border.all(color: _cardBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x145A6CEA),
                      blurRadius: 18,
                      offset: Offset(0, 10),
                    ),
                  ],
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white, Color(0xFFF8FAFF)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    Center(
                      child: Hero(
                        tag: 'jiticon4.png',
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Image.asset(
                            'assets/images/jiticon4.png', 
                            //_logoPath,
                            width: 46,
                            height: 46,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    const Text(
                      '歡迎回來',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 18),

                    TextField(
                      controller: _emailController,
                      decoration: _inputDec(
                        label: '電子信箱',
                        icon: Icons.mail_outline,
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _passwordController,
                      decoration: _inputDec(
                        label: '密碼',
                        icon: Icons.lock_outline,
                      ),
                      obscureText: true,
                    ),

                    const SizedBox(height: 20),

                    _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: _login,
                              icon: const Icon(Icons.login),
                              label: const Text(
                                '登入',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _accent,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),

                    const SizedBox(height: 12),

                    TextButton(
                      onPressed: _goToResetPassword,
                      child: const Text('忘記密碼'),
                    ),

                    const Divider(height: 28),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('還沒有帳號？'),
                        TextButton(
                          onPressed: _goToRegisterPage,
                          child: const Text(
                            '註冊',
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
    );
  }
}