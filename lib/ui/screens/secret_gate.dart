import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/secret_backend.dart';
import '../../core/secrets/encrypted_secret_store.dart';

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
      if (pw.length < 8) return setState(() => _error = 'Bitte mindestens 8 Zeichen.');
      if (pw != _repeat.text) return setState(() => _error = 'Die beiden Passwörter sind verschieden.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _locked ? await _b.unlock(pw) : await _b.setupPassword(pw);
      await widget.services.reloadSecrets();
    } on WrongPasswordException {
      if (mounted) setState(() => _error = 'Das Passwort ist falsch.');
    } catch (e) {
      widget.services.logger.error('secrets', 'Passwort-Speicher', e);
      if (mounted) setState(() => _error = 'Das hat nicht geklappt: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forget() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Passwort vergessen?'),
        content: const Text(
          'Dann lassen sich die gespeicherten Anmeldungen nicht mehr öffnen. Du kannst ein neues Passwort festlegen '
          'und dich bei Spotify, Tidal und Last.fm neu anmelden. Deine Musikbibliothek bleibt erhalten.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Anmeldungen zurücksetzen')),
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
                _locked ? 'MusicHub entsperren' : 'Kein Schlüsselspeicher gefunden',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                _locked
                    ? 'Deine Anmeldungen bei Spotify, Tidal und Last.fm sind mit einem Passwort geschützt.'
                    : 'MusicHub speichert Anmeldungen normalerweise im Schlüsselspeicher des Systems '
                        '(GNOME Keyring oder KWallet). Der läuft hier nicht. Du kannst die Anmeldungen stattdessen '
                        'mit einem Passwort verschlüsseln; das fragt MusicHub dann bei jedem Start ab.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                enabled: !_busy,
                decoration: const InputDecoration(labelText: 'Passwort', border: OutlineInputBorder()),
                onSubmitted: (_) => _locked ? _submit() : null,
              ),
              if (!_locked) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _repeat,
                  obscureText: true,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'Passwort wiederholen', border: OutlineInputBorder()),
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
                    : Text(_locked ? 'Entsperren' : 'Passwort festlegen'),
              ),
              const SizedBox(height: 8),
              if (_locked)
                TextButton(onPressed: _busy ? null : _forget, child: const Text('Passwort vergessen?'))
              else ...[
                TextButton(
                  onPressed: _busy ? null : _b.useSessionOnly,
                  child: const Text('Ohne Speichern weiter (Anmeldungen gelten bis zum Beenden)'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tipp: Mit installiertem gnome-keyring (oder KWallet) braucht MusicHub kein eigenes Passwort.',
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
