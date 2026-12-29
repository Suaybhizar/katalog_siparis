// Release derleme ciktisinda demo sifresi veya demo hesaplari kalmis mi?
//
//   flutter build web --release --dart-define=USE_FAKE_API=false
//   dart run tool/check_release_bundle.dart build/web
//
// Bulursa cikis kodu 1. CI'da her push'ta calisir.
import 'dart:convert';
import 'dart:io';

const _forbidden = ['demo1234', '@katalog.local'];
const _extensions = ['.js', '.mjs', '.wasm', '.json', '.so', '.dex'];

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr
        .writeln('Kullanim: dart run tool/check_release_bundle.dart <klasor>');
    exit(2);
  }
  final root = Directory(args.single);
  if (!root.existsSync()) {
    stderr.writeln('Klasor yok: ${root.path}');
    exit(2);
  }

  var scanned = 0;
  final hits = <String>[];
  await for (final entity in root.list(recursive: true)) {
    if (entity is! File) continue;
    if (!_extensions.any(entity.path.endsWith)) continue;
    scanned++;
    // latin1: ikili dosyalarda da bozulmadan okunur; aranan metinler ASCII.
    final content = latin1.decode(await entity.readAsBytes());
    for (final word in _forbidden) {
      if (content.contains(word)) hits.add('${entity.path}: "$word"');
    }
  }

  if (scanned == 0) {
    stderr.writeln('Taranacak dosya bulunamadi: ${root.path}');
    exit(2);
  }
  if (hits.isNotEmpty) {
    stderr.writeln('Release paketinde demo bilgisi bulundu:');
    hits.forEach(stderr.writeln);
    exit(1);
  }
  stdout.writeln('Temiz: $scanned dosyada demo bilgisi yok.');
}
