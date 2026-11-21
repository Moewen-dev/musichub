import 'dart:io';

enum LogLevel { debug, info, warning, error }

/// Einfacher Datei-Logger mit Rotation und Maskierung von Geheimnissen.
///
/// Schreibt nach `<directory>/musichub.log`. Wird die Datei größer als
/// [maxBytes], wird sie zu `musichub.1.log` usw. verschoben. Es bleiben
/// höchstens [maxFiles] Dateien erhalten.
class AppLogger {
  AppLogger({
    required this.directory,
    this.maxBytes = 1024 * 1024,
    this.maxFiles = 3,
    this.minLevel = LogLevel.info,
    DateTime Function()? now,
    this.echo = false,
  }) : _now = now ?? DateTime.now {
    directory.createSync(recursive: true);
  }

  /// Logger, der nichts schreibt (Tests, Fallback).
  static final AppLogger silent = _SilentLogger();

  final Directory directory;
  final int maxBytes;
  final int maxFiles;
  LogLevel minLevel;
  final bool echo;
  final DateTime Function() _now;

  File get currentFile => File(_path(0));

  String _path(int index) => index == 0
      ? '${directory.path}${Platform.pathSeparator}musichub.log'
      : '${directory.path}${Platform.pathSeparator}musichub.$index.log';

  void debug(String tag, String message) => log(LogLevel.debug, tag, message);
  void info(String tag, String message) => log(LogLevel.info, tag, message);
  void warning(String tag, String message, [Object? error, StackTrace? stack]) =>
      log(LogLevel.warning, tag, message, error, stack);
  void error(String tag, String message, [Object? error, StackTrace? stack]) =>
      log(LogLevel.error, tag, message, error, stack);

  void log(
    LogLevel level,
    String tag,
    String message, [
    Object? error,
    StackTrace? stack,
  ]) {
    if (level.index < minLevel.index) return;
    final buffer = StringBuffer()
      ..write(_now().toIso8601String())
      ..write(' ')
      ..write(level.name.toUpperCase().padRight(7))
      ..write(' [')
      ..write(tag)
      ..write('] ')
      ..write(message);
    if (error != null) buffer.write(' | $error');
    if (stack != null) buffer.write('\n$stack');
    final line = '${mask(buffer.toString())}\n';
    if (echo) stdout.write(line);
    try {
      _rotateIfNeeded();
      currentFile.writeAsStringSync(line, mode: FileMode.append, flush: false);
    } on FileSystemException {
      // Logging darf die App nie zum Absturz bringen.
    }
  }

  void _rotateIfNeeded() {
    final file = currentFile;
    if (!file.existsSync() || file.lengthSync() < maxBytes) return;
    final oldest = File(_path(maxFiles - 1));
    if (oldest.existsSync()) oldest.deleteSync();
    for (var i = maxFiles - 2; i >= 0; i--) {
      final f = File(_path(i));
      if (f.existsSync()) f.renameSync(_path(i + 1));
    }
  }

  static final _bearer = RegExp(r'(Bearer\s+)[A-Za-z0-9\-._~+/]+=*');
  static final _secretFields = RegExp(
    r'''(["']?\b(?:access_token|refresh_token|id_token|code|code_verifier|client_secret|password)["']?\s*[:=]\s*["']?)([^"'&\s,}]+)''',
    caseSensitive: false,
  );

  /// Ersetzt Tokens und Codes durch `***`.
  static String mask(String text) => text
      .replaceAllMapped(_bearer, (m) => '${m[1]}***')
      .replaceAllMapped(_secretFields, (m) => '${m[1]}***');
}

class _SilentLogger extends AppLogger {
  _SilentLogger() : super(directory: Directory.systemTemp);

  @override
  void log(LogLevel level, String tag, String message,
      [Object? error, StackTrace? stack]) {}
}
