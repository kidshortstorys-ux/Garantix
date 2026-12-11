import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../widgets/common.dart';

/// 1. Pantalla de bienvenida.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [GxColors.navy, Color(0xFF16206A), Color(0xFF3A2C9B)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const GxLogo(size: 44, showWord: true, light: true),
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, t, child) => Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 30 * (1 - t)),
                      child: child,
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Protege lo que compras.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          height: 1.05,
                        ),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Tus tickets, facturas y garantías en una cartera digital '
                        'segura. Te avisamos antes de que venzan.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 17,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: GxColors.navy,
                  ),
                  onPressed: () => context.go('/auth?mode=signup'),
                  child: const Text('Crear cuenta'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                  onPressed: () => context.go('/auth'),
                  child: const Text('Ya tengo cuenta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 2. Registro e inicio de sesión.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.signup = false});
  final bool signup;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late bool signup = widget.signup;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  bool _accepted = false;
  String? _error;

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (signup && !_accepted) {
      setState(() => _error = 'Debes aceptar el aviso de privacidad.');
      return;
    }
    final auth = AppScope.read(context).auth;
    _run(
      () => signup
          ? auth.signUpWithEmail(
              _name.text.trim(),
              _email.text.trim(),
              _pass.text,
            )
          : auth.signInWithEmail(_email.text.trim(), _pass.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.read(context).auth;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/welcome')),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const GxLogo(size: 48),
              const SizedBox(height: 20),
              Text(
                signup ? 'Crea tu cuenta' : 'Bienvenido de nuevo',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                signup
                    ? 'Empieza gratis con hasta 5 productos.'
                    : 'Inicia sesión para ver tus garantías.',
              ),
              const SizedBox(height: 24),
              const DemoBanner(),
              if (signup) ...[
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe tu nombre' : null,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                ),
                validator: (v) =>
                    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Correo inválido',
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('password'),
                controller: _pass,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(labelText: 'Contraseña'),
                validator: (v) =>
                    (v ?? '').length < 8 ? 'Mínimo 8 caracteres' : null,
              ),
              if (signup)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _accepted,
                  onChanged: (v) => setState(() => _accepted = v ?? false),
                  title: const Text(
                    'Acepto el Aviso de Privacidad y los Términos de uso.',
                    style: TextStyle(fontSize: 13.5),
                  ),
                )
              else
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      if (_email.text.contains('@')) {
                        _run(() => auth.sendPasswordReset(_email.text.trim()));
                        showSnack(
                          context,
                          'Si el correo existe, te enviamos un enlace.',
                        );
                      } else {
                        setState(
                          () => _error = 'Escribe tu correo para restablecer.',
                        );
                      }
                    },
                    child: const Text('¿Olvidaste tu contraseña?'),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: GxColors.danger),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('submit'),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(signup ? 'Crear cuenta' : 'Iniciar sesión'),
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('o continúa con'),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run(auth.signInWithApple),
                icon: const Icon(Icons.apple),
                label: const Text('Continuar con Apple'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run(auth.signInWithGoogle),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
                label: const Text('Continuar con Google'),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => setState(() {
                  signup = !signup;
                  _error = null;
                }),
                child: Text(
                  signup
                      ? '¿Ya tienes cuenta? Inicia sesión'
                      : '¿No tienes cuenta? Regístrate',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3. Tutorial inicial.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});
  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final _ctrl = PageController();
  int _page = 0;
  static const _steps = [
    (
      Icons.document_scanner_rounded,
      'Escanea tu ticket',
      'Toma una foto del ticket o factura. Con Premium, la IA extrae producto, marca, precio, tienda y fecha.',
    ),
    (
      Icons.verified_user_rounded,
      'Garantías verificables',
      'Solo registramos plazos que aparecen en tu comprobante, en la póliza o que tú confirmas. Nunca inventamos condiciones.',
    ),
    (
      Icons.notifications_active_rounded,
      'Avisos a tiempo',
      'Te avisamos antes de que venza cada garantía (tú eliges cuándo: de 90 días a 1 día antes) y antes de que se acabe el plazo para devolver.',
    ),
    (
      Icons.gavel_rounded,
      'Reclama con respaldo',
      'Genera solicitudes de reclamación con tus datos de compra y conoce tus derechos como consumidor en México.',
    ),
  ];

  void _finish() {
    AppScope.read(context).completeOnboarding();
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _steps.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finish,
                child: const Text('Omitir'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _ctrl,
                itemCount: _steps.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) {
                  final (icon, title, body) = _steps[i];
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            gradient: GxColors.brandGradient,
                            borderRadius: BorderRadius.circular(44),
                            boxShadow: [
                              BoxShadow(
                                color: GxColors.electric.withValues(alpha: .35),
                                blurRadius: 40,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: Icon(icon, size: 70, color: Colors.white),
                        ),
                        const SizedBox(height: 40),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          body,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, height: 1.45),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _steps.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? GxColors.electric
                          : GxColors.electric.withValues(alpha: .25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: FilledButton(
                onPressed: last
                    ? _finish
                    : () => _ctrl.nextPage(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      ),
                child: Text(last ? 'Comenzar' : 'Siguiente'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
