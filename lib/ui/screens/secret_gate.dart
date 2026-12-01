import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/secret_backend.dart';
import '../../core/secrets/encrypted_secret_store.dart';
import '../../l10n/l10n.dart';

/// Zeigt vor der App die Passwort-Abfrage, wenn der Schlüsselspeicher des
/// Systems fehlt (Linux ohne GNOME Keyring/KWallet, Pflichtenheft Kap. 10).
class SecretGate extends StatelessWidget {
  const SecretGate({super.key, required this.services, required this.child});

  final AppServices services;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: services.secretBackend,
      builder: (context, _) =>
          services.secretBackend.needsAttention ? _SecretScreen(services: services) : child,
    );
  }
}

class _SecretScreen extends StatefulWidget {
  const _SecretScreen({required this.services});
  final AppServices services;

  @override
  State<_SecretScreen> createState() => _SecretScreenState();
}

class _SecretScreenState extends State<_SecretScreen> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;
  bool _busy = false;

  SecretBackend get _b => widget.services.secretBackend;
  bool get _locked => _b.state == SecretState.locked;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pw = _password.text;
    if (!_locked) {
      if (pw.length < 8) return setState(() => _error = context.l10n.passwordTooShort);
      if (pw != _repeat.text) return setState(() => _error = context.l10n.passwordsDiffer);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _locked ? await _b.unlock(pw) : await _b.setupPassword(pw);
      await widget.services.reloadSecrets();
    } on WrongPasswordException {
      if (mounted) setState(() => _error = context.l10n.passwordWrong);
    } catch (e) {
      widget.services.logger.error('secrets', 'Passwort-Speicher', e);
      if (mounted) setState(() => _error = context.l10n.somethingFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forget() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.forgotPassword),
        content: Text(
          context.l10n.forgotPasswordText,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.resetSignIns)),
        ],
      ),
    );
    if (ok == true) {
      _b.forgetPassword();
      _password.clear();
      setState(() => _error = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Icon(_locked ? Icons.lock_outline : Icons.key_off_outlined, size: 48),
              const SizedBox(height: 16),
              Text(
                _locked ? context.l10n.unlockTitle : context.l10n.noKeyringTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                _locked
                    ? context.l10n.unlockText
                    : context.l10n.noKeyringText,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                enabled: !_busy,
                decoration: InputDecoration(labelText: context.l10n.password, border: const OutlineInputBorder()),
                onSubmitted: (_) => _locked ? _submit() : null,
              ),
              if (!_locked) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _repeat,
                  obscureText: true,
                  enabled: !_busy,
                  decoration: InputDecoration(labelText: context.l10n.repeatPassword, border: const OutlineInputBorder()),
                  onSubmitted: (_) => _submit(),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_locked ? context.l10n.unlock : context.l10n.setPassword),
              ),
              const SizedBox(height: 8),
              if (_locked)
                TextButton(onPressed: _busy ? null : _forget, child: Text(context.l10n.forgotPassword))
              else ...[
                TextButton(
                  onPressed: _busy ? null : _b.useSessionOnly,
                  child: Text(context.l10n.continueWithoutSaving),
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.keyringTip,
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
