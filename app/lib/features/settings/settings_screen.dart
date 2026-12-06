import 'package:flutter/material.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/core/product_copy.dart';
import 'package:project_echo/widgets/about_recall_dialog.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/core/user_preferences.dart';
import 'package:project_echo/services/api_service.dart';

class SettingsScreen extends StatefulWidget {
  final ApiService apiService;
  final VoidCallback onSettingsChanged;
  final VoidCallback onOpenAddKnowledge;
  final VoidCallback? onOpenLibrary;

  const SettingsScreen({super.key, required this.apiService,
    required this.onSettingsChanged, required this.onOpenAddKnowledge,
    this.onOpenLibrary});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _name = TextEditingController(text: UserPreferences.displayName);
  HealthStatus? _health;
  bool _checking = true;
  bool _saving = false;
  String _brain = AppConfig.defaultBrain;

  @override
  void initState() { super.initState(); _sync(); }

  @override
  void dispose() { _name.dispose(); super.dispose(); }

  Future<void> _sync() async {
    setState(() => _checking = true);
    final health = await widget.apiService.checkHealthStatus();
    if (!mounted) return;
    setState(() { _health = health; _checking = false; });
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _saveProfile() async {
    final name = _name.text.trim();
    if (name.isEmpty) { _message('Enter a display name.'); return; }
    setState(() => _saving = true);
    try {
      await UserPreferences.saveName(name);
      if (!mounted) return;
      widget.onSettingsChanged();
      _message('Profile updated.');
    } catch (_) { _message('Could not save your profile. Please try again.'); }
    finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _saveBrain(String? value) async {
    if (value == null) return;
    try {
      await UserPreferences.saveBrain(value);
      if (mounted) setState(() => _brain = value);
    } catch (_) { _message('Could not save your preference.'); }
  }

  Future<void> _saveSize(double? value) async {
    if (value == null) return;
    try { await UserPreferences.saveTextScale(value); }
    catch (_) { _message('Could not save text size.'); }
  }

  void _help() {
    showDialog<void>(context: context, builder: (context) => AlertDialog(
      title: const Text('Help & Support'),
      content: const SingleChildScrollView(child: Text(
        'Add your knowledge\nChoose Attach files on Home, or add a note from Library.\n\n'
        'Find an answer\nAsk a question and choose your file type and AI. Open a source reference to check the answer.\n\n'
        'Your saved data\nProfile and reading preferences stay on this device. Documents are stored in your workspace. Free demo storage may reset after a restart.'
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))],
    ));
  }

  Widget _section(String title, List<Widget> children) => Container(
    decoration: AppDecorations.elevatedCard(),
    margin: const EdgeInsets.only(bottom: 20),
    child: Material(
      color: AppColors.surfaceWhite,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
        child: Text(title, style: const TextStyle(fontSize: 12, color: AppColors.secondaryText, fontWeight: FontWeight.w600))),
      ...children,
    ]),
    ),
  );

  Widget _preference(String label, String? hint, Widget control) => Padding(
    padding: const EdgeInsets.all(18),
    child: LayoutBuilder(builder: (context, box) => box.maxWidth < 420
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (hint != null) Text(hint, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10), control,
        ])
      : Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (hint != null) Text(hint, style: Theme.of(context).textTheme.bodySmall),
        ])), const SizedBox(width: 20), SizedBox(width: 220, child: control)])),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text('Make Recall feel like your own.', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 24),
        _section('PROFILE', [
          Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _name, maxLength: 60, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Display name', helperText: 'Your name on this device')),
            const SizedBox(height: 14),
            Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: _saving ? null : _saveProfile,
              child: Text(_saving ? 'Saving…' : 'Save profile'))),
          ])),
        ]),
        _section('PREFERENCES', [
          _preference('Text size', 'Choose a comfortable reading size',
            ValueListenableBuilder<double>(valueListenable: UserPreferences.textScale,
              builder: (context, value, _) => DropdownButtonFormField<double>(
                initialValue: value, isExpanded: true,
                decoration: const InputDecoration(labelText: 'Text size'),
                items: const [DropdownMenuItem(value: 0.9, child: Text('Small')),
                  DropdownMenuItem(value: 1.0, child: Text('Standard')),
                  DropdownMenuItem(value: 1.15, child: Text('Large'))], onChanged: _saveSize))),
          const Divider(height: 1),
          const ListTile(title: Text('Language'), trailing: Text('English')),
          const Divider(height: 1),
          _preference('Default AI', 'Used when you start a conversation', DropdownButtonFormField<String>(
            initialValue: _brain, isExpanded: true, decoration: const InputDecoration(labelText: 'Default AI'),
            items: const [DropdownMenuItem(value: 'auto', child: Text('Auto')),
              DropdownMenuItem(value: 'adaption_labs', child: Text('Adaption Labs')),
              DropdownMenuItem(value: 'gemini', child: Text('Gemini'))], onChanged: _saveBrain)),
        ]),
        _section('YOUR WORKSPACE', [
          ListTile(title: const Text('Sync status'),
            subtitle: Text(_checking ? 'Checking connection…' : _health?.healthy == true
              ? 'Connected · ${_health!.recordsCount} documents' : 'Offline · Check your internet connection'),
            isThreeLine: true),
          Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Align(alignment: Alignment.centerLeft, child: OutlinedButton(onPressed: _checking ? null : _sync, child: const Text('Sync now')))),
          const Divider(height: 1),
          ListTile(title: const Text('Manage documents'), subtitle: const Text('View your saved knowledge'),
            trailing: const Icon(Icons.chevron_right), onTap: widget.onOpenLibrary ?? widget.onOpenAddKnowledge),
        ]),
        _section('HELP & ABOUT', [
          ListTile(title: const Text('Help & Support'), subtitle: const Text('Learn how to use Recall'),
            trailing: const Icon(Icons.chevron_right), onTap: _help),
          const Divider(height: 1),
          ListTile(title: const Text('About Recall'), subtitle: const Text('What makes it useful for your team'),
            trailing: const Icon(Icons.chevron_right), onTap: () => showAboutRecallDialog(context, onOpenLibrary: widget.onOpenLibrary)),
          const ListTile(title: Text('App version'), trailing: Text(ProductCopy.version)),
          ListTile(title: const Text('Answer mode'), subtitle: Text(_health?.aiConfigured == true
            ? 'AI answers with source references' : 'Document search with source references')),
        ]),
      ]),
    ))],
  );
}
