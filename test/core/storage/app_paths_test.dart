import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:path/path.dart' as p;

void main() {
  test('creates app and product image directories', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'nove_paths_test_',
    );
    addTearDown(() => tempDirectory.delete(recursive: true));

    final service = AppPathService(
      documentsDirectory: () async => tempDirectory,
    );

    final paths = await service.ensureAppPaths();

    expect(paths.appDirectoryPath, p.join(tempDirectory.path, 'ShopApp'));
    expect(
      paths.databasePath,
      p.join(tempDirectory.path, 'ShopApp', 'shop.db'),
    );
    expect(
      paths.productImagesPath,
      p.join(tempDirectory.path, 'ShopApp', 'images', 'products'),
    );
    expect(await Directory(paths.appDirectoryPath).exists(), isTrue);
    expect(await Directory(paths.productImagesPath).exists(), isTrue);
  });
}
