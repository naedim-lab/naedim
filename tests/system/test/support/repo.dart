import 'dart:io';

final Directory repoRoot = () {
  var dir = Directory.current.absolute;
  while (true) {
    if (File('${dir.path}/pubspec.yaml').existsSync() &&
        Directory('${dir.path}/contracts').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('Run tests from inside the naedim repository');
    }
    dir = parent;
  }
}();

File outFile(String relative) => File('${repoRoot.path}/out/$relative');

File contract(String relative) => File('${repoRoot.path}/contracts/$relative');
