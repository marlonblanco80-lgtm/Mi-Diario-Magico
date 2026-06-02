import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/diary_provider.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with TickerProviderStateMixin {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _smsCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLogin = true;
  bool _loading = false;
  String? _error;
  String? _mode;

  String? _verificationId;
  String? _phoneError;

  late AnimationController _floatCtrl;
  late Animation<double> _floatAnim;

  final _emojis = ['📔', '✨', '🌈', '🌟', '🎨'];

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    )..repeat(reverse: true);
    _floatAnim = Tween<double>(begin: -8, end: 8).animate(
      CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _phoneCtrl.dispose();
    _smsCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      final auth = context.read<DiaryProvider>().authService;
      if (_isLogin) {
        await auth.signInWithEmail(_emailCtrl.text.trim(), _passCtrl.text);
      } else {
        await auth.signUpWithEmail(_emailCtrl.text.trim(), _passCtrl.text);
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = {
          'user-not-found': '¿Quién eres? 🤔 No encontramos ese correo',
          'wrong-password': 'Contraseña incorrecta 🫣 ¿la olvidaste?',
          'email-already-in-use': 'Ya hay un usuario con ese correo 📧',
          'weak-password': 'La contraseña es muy débil, mínimo 6 carácteres 💪',
          'invalid-email': 'Eso no parece un correo válido 🙈',
          'invalid-credential': 'Correo o contraseña inválidos 🤷',
          'channel-error': 'Algo salió mal... intenta de nuevo 🫠',
        }[e.code] ?? 'Error: ${e.code} 😅';
      });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() { _loading = true; _error = null; });
    try {
      await context.read<DiaryProvider>().authService.signInWithGoogle();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'canceled' && e.code != 'popup-closed-by-user') {
        setState(() => _error = e.code == 'configuration-not-found'
            ? e.message ?? 'Google Sign-In no configurado'
            : 'Error con Google: ${e.code} 😅');
      }
    } catch (e) {
      setState(() => _error = 'No pudimos conectar con Google 🤷‍♂️');
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _sendPhoneCode() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty) {
      setState(() => _phoneError = 'Ingresa un número telefónico 📱');
      return;
    }
    setState(() { _loading = true; _phoneError = null; });
    try {
      final auth = context.read<DiaryProvider>().authService;
      await auth.signInWithPhone(
        phone,
        (credential) async {
          await FirebaseAuth.instance.signInWithCredential(credential);
        },
        (exception) {
          setState(() {
            _phoneError = {
              'invalid-phone-number': 'Número inválido 📵',
              'too-many-requests': 'Muchos intentos, espera un poco ⏳',
            }[exception.code] ?? 'Error: ${exception.code} 😅';
          });
        },
        (verificationId, resendToken) {
          setState(() {
            _verificationId = verificationId;
            _loading = false;
          });
        },
        (_) {},
      );
    } catch (e) {
      setState(() => _phoneError = 'Error al enviar código 😅');
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _verifySmsCode() async {
    final code = _smsCtrl.text.trim();
    if (code.isEmpty || _verificationId == null) return;
    setState(() { _loading = true; _phoneError = null; });
    try {
      final auth = context.read<DiaryProvider>().authService;
      await auth.verifyPhoneCode(_verificationId!, code);
    } on FirebaseAuthException catch (e) {
      setState(() {
        _phoneError = e.code == 'invalid-verification-code' ? 'Código incorrecto 🤨' : 'Error: ${e.code}';
      });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              theme.colorScheme.primary,
              theme.colorScheme.tertiary,
              theme.colorScheme.secondary,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: size.height - MediaQuery.of(context).padding.top),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      AnimatedBuilder(
                        animation: _floatAnim,
                        builder: (context, child) => Transform.translate(
                          offset: Offset(0, _floatAnim.value),
                          child: child,
                        ),
                        child: Text(
                          _emojis[DateTime.now().second % _emojis.length],
                          style: const TextStyle(fontSize: 80),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Mi Diario Mágico',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          shadows: [Shadow(color: Colors.black38, blurRadius: 8, offset: const Offset(2, 2))],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _randomGreeting(),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: Colors.white.withAlpha(220),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const Spacer(flex: 2),

                      if (_mode == 'email') ...[
                        _buildEmailCard(theme),
                      ] else if (_mode == 'phone') ...[
                        _buildPhoneCard(theme),
                      ] else ...[
                        _buildMethodButtons(theme),
                      ],

                      const Spacer(flex: 1),
                      if (_mode == null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const AuthScreen()),
                            ),
                            child: Text(
                              'Desliza y baila 🕺',
                              style: TextStyle(color: Colors.white.withAlpha(150), fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMethodButtons(ThemeData theme) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: _loading ? null : _signInWithGoogle,
            icon: _loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('G', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            label: Text(_loading ? 'Conectando...' : 'Continuar con Google', style: const TextStyle(fontSize: 16)),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: _loading ? null : () => setState(() { _mode = 'email'; _error = null; _isLogin = true; }),
            icon: const Icon(Icons.email_outlined, size: 22),
            label: const Text('Correo electrónico', style: TextStyle(fontSize: 16)),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white.withAlpha(30),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              side: BorderSide(color: Colors.white.withAlpha(80)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: _loading
                ? null
                : () {
                    if (kIsWeb) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('El inicio por teléfono solo está disponible en la app Android 📱'),
                        behavior: SnackBarBehavior.floating,
                      ));
                    } else {
                      setState(() { _mode = 'phone'; _phoneError = null; _verificationId = null; });
                    }
                  },
            icon: const Icon(Icons.phone_android_outlined, size: 22),
            label: const Text('Número telefónico', style: TextStyle(fontSize: 16)),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white.withAlpha(30),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              side: BorderSide(color: Colors.white.withAlpha(80)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withAlpha(230))),
          ),
      ],
    );
  }

  Widget _buildEmailCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(240),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(_isLogin ? 'Iniciar sesión' : 'Crear cuenta', style: theme.textTheme.titleLarge?.copyWith(color: Colors.black87))),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.black54),
                  onPressed: () => setState(() { _mode = null; _error = null; }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _isLogin ? 'Qué bueno verte de nuevo 🥳' : '¡Únete a la aventura! 🚀',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.red.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withAlpha(60)),
                ),
                child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Correo electrónico',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.email_outlined, color: Colors.deepPurple),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa tu correo' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Contraseña',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.lock_outline, color: Colors.deepPurple),
              ),
              validator: (v) => v == null || v.length < 6 ? 'Mínimo 6 caracteres' : null,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _loading ? null : _submitEmail,
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: _loading
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(_isLogin ? 'Entrar 🎉' : 'Crear cuenta 🚀', style: const TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: () => setState(() { _isLogin = !_isLogin; _error = null; }),
                child: Text(
                  _isLogin ? '¿No tienes cuenta? ¡Regístrate! ✨' : '¿Ya tienes cuenta? Inicia sesión 👋',
                  style: const TextStyle(color: Colors.deepPurple),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(240),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Teléfono 📱', style: theme.textTheme.titleLarge?.copyWith(color: Colors.black87))),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.black54),
                onPressed: () => setState(() { _mode = null; _phoneError = null; _verificationId = null; }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _verificationId != null ? 'Te enviamos un código SMS 📨' : 'Ingresa tu número y te mandamos un código',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 16),
          if (_phoneError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.red.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withAlpha(60)),
              ),
              child: Text(_phoneError!, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ),
          if (_verificationId == null) ...[
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Número telefónico',
                hintText: '+52 555 123 4567',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.phone_android, color: Colors.deepPurple),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _loading ? null : _sendPhoneCode,
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: _loading
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Enviar código 📨', style: TextStyle(fontSize: 16)),
              ),
            ),
          ] else ...[
            TextFormField(
              controller: _smsCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Código SMS',
                hintText: '123456',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.message_outlined, color: Colors.deepPurple),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _loading ? null : _verifySmsCode,
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: _loading
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Verificar ✅', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _sendPhoneCode,
                child: const Text('Reenviar código 🔄', style: TextStyle(color: Colors.deepPurple)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _randomGreeting() {
    final greetings = [
      '¡Tu aventura secreta empieza aquí! 🦸',
      '¿Listo para escribir tu historia? 📖',
      'Guarda tus recuerdos más épicos 🏰',
      'Este es tu rincón mágico ✨',
      'Donde tus secretos están a salvo 🤫',
      'Cada día es una nueva página 📄',
      '¡A escribir se ha dicho! 🖊️',
    ];
    return greetings[DateTime.now().second % greetings.length];
  }
}
