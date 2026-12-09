import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Only bounded local storage work happens before the first frame. No network
  // request, splash page, retry page, or fixed display delay gates runApp.
  final dependencies = await AppDependencies.bootstrap();
  runApp(PrintineApp(dependencies: dependencies));
}
