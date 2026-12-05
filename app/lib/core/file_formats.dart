/// Categories match GET /file-formats/ and question source_type on the API.
class FileFormats {
  static const labels = <String, String>{
    'all': 'All files', 'pdf': 'PDF', 'document': 'Documents',
    'spreadsheet': 'Spreadsheets', 'presentation': 'Presentations',
    'image': 'Images', 'audio': 'Audio', 'video': 'Video', 'txt': 'Text / Code',
  };
  static const extensions = <String, List<String>>{
    'pdf': ['pdf'], 'document': ['docx', 'doc', 'odt', 'rtf'],
    'spreadsheet': ['xlsx', 'xls', 'ods', 'csv', 'tsv'], 'presentation': ['pptx', 'ppt', 'odp'],
    'image': ['png', 'jpg', 'jpeg', 'webp', 'bmp', 'tif', 'tiff', 'gif'],
    'audio': ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac', 'opus', 'wma'],
    'video': ['mp4', 'mov', 'mkv', 'webm', 'avi', 'mpeg', 'mpg', 'm4v'],
    'txt': ['txt', 'md', 'markdown', 'json', 'jsonl', 'xml', 'html', 'htm', 'yaml', 'yml', 'log', 'ini', 'cfg', 'toml', 'sql', 'py', 'js', 'ts', 'tsx', 'jsx', 'dart', 'java', 'c', 'cpp', 'h', 'hpp', 'cs', 'go', 'rs', 'sh', 'ps1', 'css', 'srt', 'vtt', 'tex'],
  };
  static List<String> forGroup(String? group) => group == null || group == 'all'
      ? extensions.values.expand((value) => value).toList()
      : extensions[group] ?? [group];
}
