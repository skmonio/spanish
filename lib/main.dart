import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:spans/app_theme.dart';
import 'package:spans/screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const SpansApp());
}

class SpansApp extends StatelessWidget {
  const SpansApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spans',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const HomeScreen(),
    );
  }
}
