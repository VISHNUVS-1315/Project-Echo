import 'package:flutter/material.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/services/api_service.dart';

class AskEchoScreen extends StatefulWidget {
  const AskEchoScreen({super.key});

  @override
  State<AskEchoScreen> createState() => _AskEchoScreenState();
}

class _AskEchoScreenState extends State<AskEchoScreen> {
  late ApiService _apiService;
  bool _isLoading = false;
  String? _error;
  final TextEditingController _questionController = TextEditingController();
  String _selectedProject = '';
  List<String> _projects = [];
  String? _currentProject;

  @override
  void initState() {
    super.initState();
    _apiService = ApiService();
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    try {
      final records = await _apiService.listRecords();
      final projects = <String>[];
      for (var record in records) {
        if (record.project != null) {
          projects.add(record.project!);
        }
      }
      setState(() {
        _projects = ['All Projects', ...projects.toList()..sort()];
        _currentProject = _projects.first;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    }
  }

  Future<void> _askQuestion() async {
    final question = _questionController.text.trim();
    if (question.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final request = QuestionRequest(
        question: question,
        project: _currentProject == 'All Projects' ? null : _currentProject,
      );
      final response = await _apiService.askQuestion(request);

      if (!context.mounted) return;
      _showAnswerDialog(response);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _showAnswerDialog(AnswerResponse response) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Echo Answer'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(response.answer),
              if (response.references.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('References:', style: TextStyle(fontWeight: FontWeight.bold)),
                ...response.references.map((ref) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('• ${ref['title']}'),
                      Text(
                        'Source: ${ref['source_type']}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      Text(
                        'Snippet: ${ref['snippet']}',
                        style: const TextStyle(fontSize: 12, color: Colors.indigo),
                      ),
                    ],
                  ),
                )),
              ] else ...[
                const SizedBox(height: 12),
                const Text(
                  'No specific references found.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
              if (response.insufficientEvidence) ...[
                const SizedBox(height: 12),
                const Text(
                  'Insufficient evidence found in records.',
                  style: TextStyle(fontSize: 12, color: Colors.orange, fontStyle: FontStyle.italic),
                ),
              ],
              if (response.searchOnly) ...[
                const SizedBox(height: 12),
                const Text(
                  'Search-only mode: AI unavailable, showing matching records only.',
                  style: TextStyle(fontSize: 12, color: Colors.purple),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ask Recall'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                _currentProject = value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'All Projects',
                child: Text('All Projects'),
              ),
              ..._projects.map((project) => PopupMenuItem(
                value: project,
                child: Text(project),
              )),
            ],
          ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _askQuestion,
        tooltip: 'Ask Question',
        child: _isLoading
            ? const CircularProgressIndicator()
            : const Icon(Icons.send),
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error: $_error', style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _askQuestion,
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Project selector
          if (_projects.isNotEmpty) ...[
            const Text(
              'Select project:',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            DropdownButton<String>(
              value: _currentProject,
              items: [
                const DropdownMenuItem(
                  value: 'All Projects',
                  child: Text('All Projects'),
                ),
                ..._projects.map((project) => DropdownMenuItem(
                  value: project,
                  child: Text(project),
                )),
              ],
              onChanged: (value) {
                setState(() {
                  _currentProject = value ?? 'All Projects';
                });
              },
            ),
            const SizedBox(height: 24),
          ],

          // Question input
          const Text(
              'Ask a question about your project memory:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
          TextField(
            controller: _questionController,
            decoration: const InputDecoration(
              hintText:
                  'e.g. "Why was this decision made?" or "What happened after that?"',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
              isDense: true,
            ),
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 16),

          // Ask button
          ElevatedButton(
            onPressed: _askQuestion,
            child: _isLoading
                ? const CircularProgressIndicator(
                    strokeWidth: 2,
                  )
                : const Text('Ask Recall'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
          ),
        ],
      ),
    );
  }
}