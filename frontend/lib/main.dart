import 'package:flutter/material.dart';
import 'views/live_list_view.dart';

void main() {
  runApp(const WhatnotBrazzaApp());
}

class WhatnotBrazzaApp extends StatelessWidget {
  const WhatnotBrazzaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Whatnot Brazza',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F0F1A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFF007F), // Neon Pink
          secondary: Color(0xFF39FF14), // Neon Green
          surface: Color(0xFF1E1E2E),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      home: const LiveListView(),
    );
  }
}
