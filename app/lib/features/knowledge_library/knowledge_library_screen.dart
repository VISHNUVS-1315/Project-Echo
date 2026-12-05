import 'package:flutter/material.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/services/api_service.dart';

class KnowledgeLibraryScreen extends StatefulWidget {
  const KnowledgeLibraryScreen({super.key});

  @override
  State<KnowledgeLibraryScreen> createState() =>
      _KnowledgeLibraryScreenState();
}

class _KnowledgeLibraryScreenState extends State<KnowledgeLibraryScreen> {
  late ApiService _apiService;
  List<KnowledgeRecord> _records = [];
  bool _isLoading = true;
  String? _error;
  String? _selectedProject;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _newRecordDate = '';

  @override
  void initState() {
    super.initState();
    _apiService = ApiService();
    _loadRecords();
  }

  Future<void> _loadRecords({String? project}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final records = await _apiService.listRecords(project: project);
      setState(() {
        _records = records;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _deleteRecord(KnowledgeRecord record) {
    // TODO: Implement delete
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Knowledge Library'),
        actions: [
          if (_records.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) {
                setState(() {
                  _selectedProject = value;
                  _loadRecords(project: value);
                });
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: '',
                  child: Text('All Projects'),
                ),
                ..._records.map((record) => PopupMenuItem(
                      value: record.project ?? 'uncategorized',
                      child: Text(record.project ?? 'Uncategorized'),
                    )),
              ],
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _addRecord,
        tooltip: 'Add Record',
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
              onPressed: _loadRecords,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_records.isEmpty) {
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
              hintText: 'Search records...',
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

        // Records list
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: _records.length,
            itemBuilder: (context, index) {
              final record = _records[index];
              return _buildRecordCard(record);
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
          Icon(Icons.book_outlined, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'No records yet',
            style: TextStyle(fontSize: 18, color: Colors.grey),
          ),
          SizedBox(height: 8),
          Text(
            'Add records via the FAB or by importing files',
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(KnowledgeRecord record) {
    final isSearchMatch = _searchQuery.isEmpty ||
        record.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
        record.content.toLowerCase().contains(_searchQuery.toLowerCase());

    if (!isSearchMatch) {
      return const SizedBox.shrink();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          record.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${record.sourceType.toUpperCase()} • ${record.project ?? 'No Project'}',
        ),
        trailing: const Icon(Icons.arrow_forward_ios,
            size: 16),
        onTap: () {
          // Navigate to detail or ask echo with this record's content
          // For now, show a snack bar
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Record added successfully'),
              duration: Duration(seconds: 1),
            ),
          );
        },
      ),
    );
  }

  Future<void> _addRecord() async {
    // Show a dialog to add a new record
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    final projectController = TextEditingController();
    String? newDate;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Record'),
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
              TextField(
                controller: contentController,
                decoration: const InputDecoration(
                  labelText: 'Content',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: projectController,
                decoration: const InputDecoration(
                  labelText: 'Project (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                title: const Text('Date Recorded'),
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
              final newRecord = KnowledgeRecord(
                id: DateTime.now().millisecond.toString(),
                title: titleController.text,
                content: contentController.text,
                sourceType: 'note',
                project: projectController.text.isNotEmpty
                    ? projectController.text
                    : null,
                dateAdded: DateTime.now().toString(),
                dateRecorded: newDate,
                metadata: {},
              );

              try {
                final created = await _apiService.createRecord(newRecord);
                _loadRecords();
                if (mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Record added successfully')),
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