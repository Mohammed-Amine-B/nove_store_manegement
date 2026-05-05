import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppPaths {
  const AppPaths({
    required this.appDirectoryPath,
    required this.databasePath,
    required this.productImagesPath,
  });

  final String appDirectoryPath;
  final String databasePath;
  final String productImagesPath;
}

class AppPathService {
  const AppPathService({Future<Directory> Function()? documentsDirectory})
    : _documentsDirectoryOverride = documentsDirectory;

  Future<AppPaths> ensureAppPaths() async {
    final documentsDirectory = await _documentsDirectory();
    final appDirectory = Directory(p.join(documentsDirectory.path, 'ShopApp'));
    final productImagesDirectory = Directory(
      p.join(appDirectory.path, 'images', 'products'),
    );

    await appDirectory.create(recursive: true);
    await productImagesDirectory.create(recursive: true);

    return AppPaths(
      appDirectoryPath: appDirectory.path,
      databasePath: p.join(appDirectory.path, 'shop.db'),
      productImagesPath: productImagesDirectory.path,
    );
  }

  Future<Directory> _documentsDirectory() {
    return _documentsDirectoryOverride?.call() ??
        getApplicationDocumentsDirectory();
  }

  final Future<Directory> Function()? _documentsDirectoryOverride;
}
