import 'package:flutter/material.dart';
import 'package:project_echo/features/knowledge_library/knowledge_library_screen.dart';
import 'package:project_echo/features/ask_echo/ask_echo_screen.dart';
import 'package:project_echo/features/project_memory/project_memory_screen.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/services/api_service.dart';

void main() {
  AppConfig.configure(baseUrl: 'http://10.0.2.2:8000');
  runApp(const ProjectEchoApp());
}

class ProjectEchoApp extends StatelessWidget {
  const ProjectEchoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Project Echo',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A76D2),
          brightness: Brightness.light,
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 32),
          bodyLarge: TextStyle(fontSize: 16),
          bodyMedium: TextStyle(fontSize: 14),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A76D2),
          brightness: Brightness.dark,
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const HomeScreen(),
        '/knowledge': (context) => const KnowledgeLibraryScreen(),
        '/ask': (context) => const AskEchoScreen(),
        '/memory': (context) => const ProjectMemoryScreen(),
      },
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Project Echo'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'AI Organizational Memory',
              style: TextStyle(fontSize: 24, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                Navigator.pushNamed(context, '/knowledge');
              },
              child: const Text('Knowledge Library'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.pushNamed(context, '/ask');
              },
              child: const Text('Ask Echo'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.pushNamed(context, '/memory');
              },
              child: const Text('Project Memory'),
            ),
          ],
        ),
      ),
    );
  }
}