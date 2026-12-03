import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../assets/asset_paths.dart';
import '../state/session_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/chrome_panel.dart';
import '../widgets/planet_backdrop.dart';

class AccessScreen extends StatefulWidget {
  const AccessScreen({super.key});

  @override
  State<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends State<AccessScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _commander = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _commander.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final progression = SessionScope.of(context);
    try {
      if (_register) {
        await progression.signUp(
          email: _email.text,
          password: _password.text,
          commanderName: _commander.text,
        );
      } else {
        await progression.signIn(
          email: _email.text,
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? e.code);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final short = MediaQuery.sizeOf(context).height < 500;
    final logoHeight = short ? 40.0 : 64.0;
    final gap = short ? 6.0 : 12.0;

    return Scaffold(
      body: PlanetBackdrop(
        assetPath: AssetPaths.tatooine,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: ChromePanel(
                  padding: EdgeInsets.all(short ? 12 : 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        AssetPaths.logo,
                        height: logoHeight,
                        fit: BoxFit.contain,
                      ),
                      SizedBox(height: gap),
                      Text(
                        _register ? 'CREATE COMMANDER' : 'COMMANDER ACCESS',
                        style: const TextStyle(
                          letterSpacing: 2,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.accent,
                        ),
                      ),
                      SizedBox(height: gap),
                      if (_register) ...[
                        TextField(
                          controller: _commander,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Commander name',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        SizedBox(height: short ? 6 : 10),
                      ],
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      SizedBox(height: short ? 6 : 10),
                      TextField(
                        controller: _password,
                        obscureText: true,
                        onSubmitted: (_) => _busy ? null : _submit(),
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      if (_error != null) ...[
                        SizedBox(height: gap),
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.redAccent),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      SizedBox(height: gap),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(_register ? 'SIGN UP' : 'ENTER BASE'),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _register = !_register;
                                  _error = null;
                                }),
                        child: Text(
                          _register
                              ? 'Have an account? Sign in'
                              : 'Create commander',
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
}
