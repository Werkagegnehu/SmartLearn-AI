import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<Map<String, dynamic>> _aiProviders = [
    {
      'name': 'Google Gemini 2.0 Flash / Pro',
      'provider': 'gemini',
      'status': 'Active',
      'latency': '240 ms',
      'callsToday': 1420,
      'isDefault': true,
    },
    {
      'name': 'OpenAI GPT-4o & GPT-4o-mini',
      'provider': 'openai',
      'status': 'Active',
      'latency': '380 ms',
      'callsToday': 890,
      'isDefault': false,
    },
    {
      'name': 'Anthropic Claude 3.5 Sonnet',
      'provider': 'claude',
      'status': 'Active',
      'latency': '410 ms',
      'callsToday': 620,
      'isDefault': false,
    },
  ];

  final List<Map<String, dynamic>> _auditLogs = [
    {
      'event': 'Administrator Login via Secure Session',
      'actor': 'admin@smartlearn.ai',
      'ip': 'Internal Gateway (Loopback)',
      'time': 'Just now',
      'severity': 'INFO',
    },
    {
      'event': 'Public Registration: Student Account Created',
      'actor': 'selam.kebede@gmail.com',
      'ip': 'Mobile App Client',
      'time': '12 mins ago',
      'severity': 'INFO',
    },
    {
      'event': 'RAG Vector Ingestion: Grade 12 Physics Textbook',
      'actor': 'System RAG Worker',
      'ip': 'Backend Service',
      'time': '1 hour ago',
      'severity': 'SUCCESS',
    },
    {
      'event': 'Failed Authentication Attempt (Rate Limited)',
      'actor': 'unknown_user@bot.net',
      'ip': '197.156.102.12',
      'time': '3 hours ago',
      'severity': 'WARNING',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Strict Security Guard Check
    if (user == null || user.role != 'admin') {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.security, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                '403 Forbidden',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red),
              ),
              const SizedBox(height: 8),
              const Text('Administrator privileges strictly required.'),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  ref.read(authStateProvider.notifier).logout();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                    (route) => false,
                  );
                },
                child: const Text('Return to Login'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.admin_panel_settings, color: Colors.white, size: 22),
            SizedBox(width: 8),
            Text('SmartLearn Admin Console', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        backgroundColor: const Color(0xFF991B1B), // Dark Crimson Admin
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, size: 20),
            tooltip: 'Sign Out Admin',
            onPressed: () {
              ref.read(authStateProvider.notifier).logout();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                (route) => false,
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amberAccent,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
          tabs: const [
            Tab(icon: Icon(Icons.health_and_safety_outlined, size: 18), text: 'System'),
            Tab(icon: Icon(Icons.smart_toy_outlined, size: 18), text: 'AI Providers'),
            Tab(icon: Icon(Icons.manage_accounts_outlined, size: 18), text: 'Users'),
            Tab(icon: Icon(Icons.security_outlined, size: 18), text: 'Audit Logs'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: SYSTEM HEALTH & DB
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // System Health Banner
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF991B1B), Color(0xFFDC2626)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF991B1B).withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, size: 44, color: Colors.white),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'All Systems Operational',
                            style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'PostgreSQL 18 Connected • FastAPI Engine Online',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Metric Cards
              Row(
                children: [
                  _buildMetricCard('PostgreSQL 18', 'Active Pool', Icons.storage, Colors.indigo),
                  const SizedBox(width: 10),
                  _buildMetricCard('API Latency', '18 ms avg', Icons.speed, Colors.green),
                  const SizedBox(width: 10),
                  _buildMetricCard('Vector RAG', 'Embedded', Icons.hub, Colors.purple),
                ],
              ),
              const SizedBox(height: 20),

              // Database Status Details
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.data_usage, color: Colors.blue),
                          SizedBox(width: 8),
                          Text('Database Diagnostics', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      const Divider(height: 20),
                      _buildDiagRow('Database Engine', 'PostgreSQL 18 (Production Pool)'),
                      _buildDiagRow('Connection Pool', '10 active / 20 max overflow'),
                      _buildDiagRow('Fallback Resilience', 'SQLite Local Mirror Ready'),
                      _buildDiagRow('Argon2 Password Hash', 'Enabled (600,000 rounds)'),
                      _buildDiagRow('Session JWT Expiration', '24 Hours Access / 7 Days Refresh'),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // TAB 2: AI PROVIDERS CONFIGURATION
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Configured AI Engines', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Multi-Provider Active', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ..._aiProviders.map((p) => Card(
                    elevation: 1.5,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: p['isDefault'] as bool
                            ? Colors.green.withValues(alpha: 0.15)
                            : Colors.blue.withValues(alpha: 0.15),
                        child: Icon(
                          p['isDefault'] as bool ? Icons.star : Icons.smart_toy,
                          color: p['isDefault'] as bool ? Colors.green : Colors.blue,
                        ),
                      ),
                      title: Row(
                        children: [
                          Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          if (p['isDefault'] as bool) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(6)),
                              child: const Text('DEFAULT', style: TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        'Status: ${p['status']} • Latency: ${p['latency']} • Calls: ${p['callsToday']}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Switch(
                        value: true,
                        activeThumbColor: Colors.green,
                        onChanged: (val) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${p['name']} configuration updated.')),
                          );
                        },
                      ),
                    ),
                  )),
            ],
          ),

          // TAB 3: USER & ROLE MANAGEMENT
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Active Platform Accounts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Colors.blue, child: Icon(Icons.school, color: Colors.white)),
                  title: const Text('Abebe Bikila', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: const Text('student@smartlearn.ai • Grade 12 Natural Science'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                    child: const Text('Student', style: TextStyle(color: Colors.blue, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Colors.indigo, child: Icon(Icons.co_present, color: Colors.white)),
                  title: const Text('Prof. Abebe Bekele', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: const Text('teacher@smartlearn.ai • Mathematics & AI'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.indigo.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                    child: const Text('Teacher', style: TextStyle(color: Colors.indigo, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Colors.red, child: Icon(Icons.admin_panel_settings, color: Colors.white)),
                  title: const Text('System Administrator', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: const Text('admin@smartlearn.ai • Full Superuser Access'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                    child: const Text('Admin', style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),

          // TAB 4: AUDIT LOGS & SECURITY
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('System Audit & Security Logs', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ..._auditLogs.map((log) {
                final isWarning = log['severity'] == 'WARNING';
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isWarning ? Colors.red.withValues(alpha: 0.15) : Colors.green.withValues(alpha: 0.15),
                      child: Icon(
                        isWarning ? Icons.warning_amber : Icons.shield_outlined,
                        color: isWarning ? Colors.red : Colors.green,
                        size: 20,
                      ),
                    ),
                    title: Text(log['event'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text('${log['actor']} • ${log['ip']} • ${log['time']}', style: const TextStyle(fontSize: 11)),
                    trailing: Text(
                      log['severity'] as String,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isWarning ? Colors.red : Colors.grey,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String val, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 2),
            Text(val, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
