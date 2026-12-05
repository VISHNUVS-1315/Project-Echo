import 'package:flutter/material.dart';
import 'package:project_echo/features/project_memory/timeline_model.dart';
import 'package:project_echo/services/api_service.dart';

class ProjectMemoryScreen extends StatefulWidget {
  const ProjectMemoryScreen({super.key});

  @override
  State<ProjectMemoryScreen> createState() => _ProjectMemoryScreenState();
}

class _ProjectMemoryScreenState extends State<ProjectMemoryScreen> {
  late ApiService _apiService;
  List<TimelineEntry> _timeline = [];
  bool _isLoading = true;
  String? _error;
  String? _selectedProject;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _newEntryDate = '';

  @override
  void initState() {
    super.initState();
    _apiService = ApiService();
    _loadTimeline();
  }

  Future<void> _loadTimeline({String? project}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final entries = await _apiService.listTimeline(project: project);
      setState(() {
        _timeline = entries;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _deleteTimelineEntry(TimelineEntry entry) {
    // TODO: Implement delete
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Project Memory'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                _selectedProject = value;
                _loadTimeline(project: value);
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: '',
                child: Text('All Projects'),
              ),
              ..._timeline.map((entry) => PopupMenuItem(
                      value: entry.project ?? 'Uncategorized',
                      child: Text(entry.project ?? 'Uncategorized'),
                    )),
            ],
          ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTimelineEntry,
        tooltip: 'Add Entry',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red),
            SizedBox(height: 16),
            Text('Error occurred'),
            SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadTimeline,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_timeline.isEmpty) {
      return _buildEmptyState();
    }

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search timeline...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
          ),
        ),

        // Timeline list
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: _timeline.length,
            itemBuilder: (context, index) {
              final entry = _timeline[index];
              return _buildTimelineEntry(entry);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.calendar_today_outlined, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'No timeline entries yet',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
          SizedBox(height: 8),
          Text(
            'Add entries via the FAB or when new records are saved',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineEntry(TimelineEntry entry) {
    final isSearchMatch = _searchQuery.isEmpty ||
        entry.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
        (entry.content ?? '').toLowerCase().contains(_searchQuery.toLowerCase());

    if (!isSearchMatch) {
      return const SizedBox.shrink();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(entry.title),
        subtitle: Text(
          '${entry.date} • ${entry.type}',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        trailing: const Icon(Icons.arrow_forward_ios,
            size: 16),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Timeline entry added'),
              duration: Duration(seconds: 1),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addTimelineEntry() async {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    String selectedType = 'update';
    String? newDate;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Timeline Entry'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedType,
                decoration: const InputDecoration(
                  labelText: 'Type',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'decision',
                    child: Text('Decision'),
                  ),
                  DropdownMenuItem(
                    value: 'meeting',
                    child: Text('Meeting'),
                  ),
                  DropdownMenuItem(
                    value: 'update',
                    child: Text('Update'),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedType = value ?? 'update';
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentController,
                decoration: const InputDecoration(
                  labelText: 'Content (optional)',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              ListTile(
                title: const Text('Date'),
                trailing: Text(
                  newDate ?? 'Not set',
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    setState(() {
                      newDate = '${picked.year}-${picked.month}-${picked.day}';
                    });
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newEntry = TimelineEntry(
                id: DateTime.now().millisecond.toString(),
                recordId: '',
                title: titleController.text,
                date: newDate ?? '',
                type: selectedType,
                content: contentController.text.isNotEmpty
                    ? contentController.text
                    : null,
                project: _selectedProject,
              );

              try {
                // Add via API
                final added = await _apiService.addTimelineEntry(newEntry);
                _loadTimeline();
                if (mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Timeline entry added')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}