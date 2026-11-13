import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/localization/language_provider.dart';
import 'package:smartlearn_ai/core/theme/theme_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/teacher/presentation/teacher_dashboard_screen.dart';
import 'package:smartlearn_ai/features/admin/presentation/admin_dashboard_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final currentLocale = ref.watch(languageProvider);
    final authState = ref.watch(authStateProvider);
    final user = authState.user;

    final isAdmin = user?.role == 'admin';
    final isTeacher = user?.role == 'teacher' || isAdmin;

    return Scaffold(
      appBar: AppBar(
        title: Text(ref.watch(translationProvider('profile'))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User Info Header
          Center(
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.indigo,
                  child: Icon(Icons.person, size: 60, color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  user?.fullName ?? 'Alex Johnson',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.email ?? 'alex.johnson@smartlearn.ai',
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Chip(label: Text('Role: ${(user?.role ?? "student").toUpperCase()}')),
              ],
            ),
          ),
          const SizedBox(height: 24),

          if (isTeacher) ...[
            const Divider(),
            const SizedBox(height: 12),
            const Text('Privileged Dashboards', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            
            if (isTeacher)
              ListTile(
                leading: const Icon(Icons.school, color: Colors.indigo),
                title: const Text('Instructor Dashboard'),
                subtitle: const Text('Manage courses and students'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()));
                },
              ),
            
            if (isAdmin)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings, color: Colors.red),
                title: const Text('Admin Dashboard', style: TextStyle(color: Colors.red)),
                subtitle: const Text('System configuration and security'),
                trailing: const Icon(Icons.chevron_right, color: Colors.red),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen()));
                },
              ),
          ],

          const SizedBox(height: 12),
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
            onTap: () async {
              await ref.read(authStateProvider.notifier).logout();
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
