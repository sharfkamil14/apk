import 'package:flutter/material.dart';

import 'api.dart';
import 'auth_page.dart';
import 'shell.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.load();
  runApp(const SharflikApp());
}

class SharflikApp extends StatelessWidget {
  const SharflikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SharflikCoin',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Api.token == null ? const AuthPage() : const Shell(),
    );
  }
}
