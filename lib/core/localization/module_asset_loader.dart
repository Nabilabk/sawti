import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:easy_localization/easy_localization.dart';

class ModuleAssetLoader extends AssetLoader {
  const ModuleAssetLoader();

  static const List<String> modules = [
    'common',
    'auth',
    'communication',
    'parent',
    'my_day',
    'settings',
    'progress',
    'therapist',
    'reminders',
    'space',
    'rewards',
    'about',
    'onboarding',
    'games',
    'voice',
    'stories',
    'boards',
    'categories',
    'calm',
    'profile',
    'notes',
    'goals',
    'stats',
    'backup',
    'agenda',
    'library',
    'summary',
    'search',
    'drawing',
    'export',
    'help',
    'setup',
    'emergency',
    'sleep',
    'messages',
    'cards',
    'album',
  ];

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async {
    final Map<String, dynamic> translations = {};

    for (final module in modules) {
      final filePath = '$path/${locale.languageCode}/$module.json';

      final jsonString = await rootBundle.loadString(filePath);
      final Map<String, dynamic> moduleData =
          jsonDecode(jsonString) as Map<String, dynamic>;

      translations[module] = moduleData;
    }

    return translations;
  }
}
