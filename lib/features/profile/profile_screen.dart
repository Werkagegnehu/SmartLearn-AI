import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final currentLocale = ref.watch(languageProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('profile'))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User Info Header
          const Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.indigo,
                  child: Icon(Icons.person, size: 60, color: Colors.white),
                ),
                SizedBox(height: 12),
                Text('Alex Johnson', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                SizedBox(height: 4),
                Text('alex.johnson@smartlearn.ai', style: TextStyle(color: Colors.grey, fontSize: 14)),
                SizedBox(height: 6),
                Chip(label: Text('Role: Student')),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 12),

          // Settings Section
          Text(ref.watch(translationProvider('settings')), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),

          // Language Selector
          ListTile(
            leading: const Icon(Icons.language, color: Colors.indigo),
            title: Text(ref.watch(translationProvider('language'))),
            subtitle: Text(_getLanguageName(currentLocale.languageCode)),
            trailing: DropdownButton<String>(
              value: currentLocale.languageCode,
              items: const [
                DropdownMenuItem(value: 'en', child: Text('English')),
                DropdownMenuItem(value: 'am', child: Text('አማርኛ (Amharic)')),
                DropdownMenuItem(value: 'om', child: Text('Afaan Oromo')),
                DropdownMenuItem(value: 'ti', child: Text('ትግርኛ (Tigrinya)')),
              ],
              onChanged: (val) {
                if (val != null) {
                  ref.read(languageProvider.notifier).setLanguage(val);
                }
              },
            ),
          ),

          // Theme Selector
          ListTile(
            leading: const Icon(Icons.brightness_6, color: Colors.indigo),
            title: Text(ref.watch(translationProvider('theme'))),
            subtitle: Text(themeMode.name.toUpperCase()),
            trailing: DropdownButton<ThemeMode>(
              value: themeMode,
              items: const [
                DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
              onChanged: (val) {
                if (val != null) {
                  ref.read(themeModeProvider.notifier).setThemeMode(val);
                }
              },
            ),
          ),

          const SizedBox(height: 24),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(ref.watch(translationProvider('logout')), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logged out successfully')));
            },
          ),
        ],
      ),
    );
  }

  String _getLanguageName(String code) {
    switch (code) {
      case 'am': return 'አማርኛ';
      case 'om': return 'Afaan Oromo';
      case 'ti': return 'ትግርኛ';
      default: return 'English';
    }
  }
}
