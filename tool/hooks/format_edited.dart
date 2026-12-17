// Claude Code PostToolUse hook: formats the .dart file Claude just edited.
// Runs locally with `dart format`, so formatting costs zero tokens.
// Always exits 0 and prints nothing, so it never adds text to Claude's context.
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  try {
    final input = await stdin.transform(utf8.decoder).join();
    final data = jsonDecode(input) as Map<String, dynamic>;
    final toolInput = data['tool_input'] as Map<String, dynamic>?;
    final path = toolInput?['file_path'] as String?;
    if (path == null || !path.endsWith('.dart')) return;
    if (!File(path).existsSync()) return;
    await Process.run('dart', ['format', path], runInShell: true);
  } catch (_) {
    // Never block Claude because of a formatting problem.
  }
  exit(0);
}
