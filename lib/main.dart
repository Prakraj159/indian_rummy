import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui/table_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const RummyApp());
}

class RummyApp extends StatelessWidget {
  const RummyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Indian Rummy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.green,
        brightness: Brightness.dark,
      ),
      // On wide screens (Windows) keep the table a phone-like width, centred.
      builder: (context, child) => ColoredBox(
        color: const Color(0xFF0B5D3B),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: child,
          ),
        ),
      ),
      home: const TableScreen(),
    );
  }
}
