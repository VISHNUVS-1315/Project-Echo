import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_echo/core/app_config.dart';

class UserPreferences {
  static String displayName = 'Recall Team';
  static final textScale = ValueNotifier<double>(1);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    displayName = prefs.getString('recall-profile-name') ?? 'Recall Team';
    final saved = prefs.getDouble('recall-text-scale') ?? 1;
    textScale.value = [0.9, 1.0, 1.15].contains(saved) ? saved : 1;
    AppConfig.setDefaultBrain(prefs.getString('recall-brain') ?? 'auto');
  }

  static Future<void> saveName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('recall-profile-name', name);
    displayName = name;
  }

  static Future<void> saveTextScale(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('recall-text-scale', value);
    textScale.value = value;
  }

  static Future<void> saveBrain(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('recall-brain', value);
    AppConfig.setDefaultBrain(value);
  }
}
