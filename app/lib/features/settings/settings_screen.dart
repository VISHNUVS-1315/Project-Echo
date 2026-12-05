import 'package:flutter/material.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/services/api_service.dart';

class SettingsScreen extends StatefulWidget {
  final ApiService apiService;
  final VoidCallback onSettingsChanged;
  final VoidCallback onOpenAddKnowledge;

  const SettingsScreen({
    super.key,
    required this.apiService,
    required this.onSettingsChanged,
    required this.onOpenAddKnowledge,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _urlController;
  String _selectedBrain = AppConfig.defaultBrain;
  HealthStatus? _health;
  bool _checking = false;
  bool _importingDemo = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.apiService.baseUrl);
    _testConnection(notifyParent: false);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection({bool notifyParent = true}) async {
    setState(() {
      _checking = true;
      _statusMessage = null;
    });
    final candidateUrl = _urlController.text.trim();
    if (candidateUrl.isNotEmpty) {
      AppConfig.configure(baseUrl: candidateUrl);
    }
    final probe = candidateUrl == widget.apiService.baseUrl ||
            candidateUrl.isEmpty
        ? widget.apiService
        : ApiService(baseUrl: AppConfig.baseUrl);
    final status = await probe.checkHealthStatus();
    if (!mounted) return;
    setState(() {
      _health = status;
      _checking = false;
      _statusMessage = status.healthy
          ? 'Connected (${status.recordsCount} records, AI: ${status.aiProvider})'
          : 'Unable to reach ${AppConfig.baseUrl}';
    });
    if (notifyParent) {
      widget.onSettingsChanged();
    }
  }

  Future<void> _importDemo() async {
    setState(() => _importingDemo = true);
    try {
      final count = await widget.apiService.importDemoDataset();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(count > 0
              ? 'Imported $count sample records.'
              : 'Sample dataset is already imported.'),
        ),
      );
      widget.onSettingsChanged();
      await _testConnection();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to import sample dataset: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _importingDemo = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = _health?.healthy ?? false;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Settings',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Configure AI Brain, backend connection, and workspace data.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),

                // AI Brain Section
                Container(
                  decoration: AppDecorations.elevatedCard(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI Brain',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mainText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Choose the default generative model used in Ask Recall.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedBrain,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Default AI Provider',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'auto',
                            child: Text('Auto (Adaption Labs + Gemini)',
                                overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'adaption_labs',
                            child: Text('Adaption Labs (qwen3.5-397b)',
                                overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'gemini',
                            child: Text('Google Gemini (3.5 Flash Lite)',
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _selectedBrain = value);
                          AppConfig.setDefaultBrain(value);
                          widget.onSettingsChanged();
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Backend Connection Section
                Container(
                  decoration: AppDecorations.elevatedCard(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Backend Connection',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.mainText,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: online
                                  ? AppColors.primaryBlack
                                  : AppColors.softGrey,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              online ? 'Connected' : 'Offline',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color:
                                    online ? Colors.white : AppColors.mainText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _urlController,
                        decoration: const InputDecoration(
                          labelText: 'Backend Base URL',
                          hintText: 'https://recall-backend-gkfo.onrender.com',
                        ),
                      ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _statusMessage!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _checking ? null : _testConnection,
                            icon: _checking
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.sync, size: 16),
                            label: const Text('Save & Test Connection'),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              _urlController.text =
                                  'https://recall-backend-gkfo.onrender.com';
                              _testConnection();
                            },
                            child: const Text('Use Cloud (Render)'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Workspace Data Section
                Container(
                  decoration: AppDecorations.elevatedCard(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Workspace & Knowledge',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mainText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add organizational records or load the sample Project Mercury dataset.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          ElevatedButton.icon(
                            onPressed: widget.onOpenAddKnowledge,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Knowledge'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _importingDemo ? null : _importDemo,
                            icon: _importingDemo
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.download_outlined, size: 18),
                            label: const Text('Import Sample Dataset'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // About Section
                Container(
                  decoration: AppDecorations.elevatedCard(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'About Recall',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mainText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Recall — Project Echo AI Organizational Memory (v1.7.0)',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Active API: ${AppConfig.baseUrl}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
