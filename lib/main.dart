import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/dependencies.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mushaf pages do not go through Flutter's image cache — MushafPageStore
  // holds its own small set of rendered pages, and caps that itself. This cap
  // is for everything else the app decodes, and is kept modest so those never
  // compete with the pages for memory on a low-end device.
  PaintingBinding.instance.imageCache
    ..maximumSize = 30
    ..maximumSizeBytes = 20 << 20; // 20 MB

  final dependencies = await AppDependencies.bootstrap();

  runApp(QuranApp(dependencies: dependencies));
}
