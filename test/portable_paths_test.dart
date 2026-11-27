import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:telegrive/core/platform/portable_paths.dart';

void main() {
  test('PortablePaths routes path_provider directories under home', () async {
    if (!Platform.isWindows) return;
    PortablePaths.install();
    final home = PortablePaths.home;

    expect((await getApplicationSupportDirectory()).path, p.join(home, 'data'));
    expect((await getApplicationDocumentsDirectory()).path, p.join(home, 'data'));
    expect((await getApplicationCacheDirectory()).path, p.join(home, 'cache'));
    expect((await getTemporaryDirectory()).path, p.join(home, 'cache', 'temp'));
    expect((await getDownloadsDirectory())?.path, p.join(home, 'downloads'));

    await Directory(PortablePaths.data).delete();
    await Directory(PortablePaths.cache).delete(recursive: true);
    await Directory(PortablePaths.downloads).delete();
  });
}
