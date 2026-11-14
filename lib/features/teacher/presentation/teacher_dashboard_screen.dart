import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/auth/presentation/auth_provider.dart';
import 'package:smartlearn_ai/features/auth/presentation/welcome_screen.dart';

class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends ConsumerState<TeacherDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<Map<String, dynamic>> _myCourses = [
    {
      'id': 1,
      'title': 'Grade 12 Physics: Electromagnetism & Modern Physics',
      'level': 'Grade 12 Natural Science',
      'students': 240,
      'lessons': 18,
      'rating': 4.9,
    },
    {
      'id': 2,
      'title': 'Computer Science: Data Structures & Algorithms',
      'level': 'University Year 2',
      'students': 185,
      'lessons': 26,
      'rating': 4.8,
    },
    {
      'id': 3,
      'title': 'Grade 11 Mathematics: Calculus & Analytical Geometry',
      'level': 'Grade 11 Natural Science',
      'students': 310,
      'lessons': 22,
      'rating': 4.95,
    },
  ];

  final List<Map<String, dynamic>> _studentSubmissions = [
    {
      'studentName': 'Abebe Bikila',
      'assignment': 'Quiz 3: Faraday’s Law of Induction',
      'course': 'Grade 12 Physics',
      'submittedAt': '2 hours ago',
      'score': '18/20 (90%)',
      'status': 'Graded',
    },
    {
      'studentName': 'Selamawit Kebede',
      'assignment': 'Midterm Exam: Binary Trees & Graphs',
      'course': 'Computer Science',
      'submittedAt': 'Yesterday',
      'score': 'Pending',
      'status': 'Needs Review',
    },
    {
      'studentName': 'Dawit Haile',
      'assignment': 'Problem Set 4: Differential Equations',
      'course': 'Grade 11 Mathematics',
      'submittedAt': '3 days ago',
      'score': '95/100',
      'status': 'Graded',
    },
  ];

  final List<Map<String, dynamic>> _announcements = [
    {
      'title': 'Mid-Semester Exam Schedule Finalized',
      'date': 'Nov 14, 2026',
      'course': 'All Courses',
      'content': 'Please ensure review sets are completed before Friday.',
    },
    {
      'title': 'Live AI Problem-Solving Session Tomorrow at 4 PM',
      'date': 'Nov 13, 2026',
      'course': 'Grade 12 Physics',
      'content': 'Interactive step-by-step calculations with SmartLearn AI Solver.',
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

  void _showCreateCourseModal() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String level = 'Grade 12';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Create New Course',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(modalCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Course Title',
                    hintText: 'e.g. Grade 12 Advanced Chemistry',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Course Description & Syllabus Summary',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: level,
                  decoration: InputDecoration(
                    labelText: 'Curriculum Academic Level',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Grade 9', child: Text('Grade 9 (MoE Curriculum)')),
                    DropdownMenuItem(value: 'Grade 10', child: Text('Grade 10 (MoE Curriculum)')),
                    DropdownMenuItem(value: 'Grade 11', child: Text('Grade 11 Preparatory')),
                    DropdownMenuItem(value: 'Grade 12', child: Text('Grade 12 Preparatory & National Exam')),
                    DropdownMenuItem(value: 'University', child: Text('University Undergraduate')),
                  ],
                  onChanged: (val) {
                    if (val != null) setModalState(() => level = val);
                  },
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isNotEmpty) {
                      setState(() {
                        _myCourses.insert(0, {
                          'id': DateTime.now().millisecondsSinceEpoch,
                          'title': title,
                          'level': level,
                          'students': 1,
                          'lessons': 0,
                          'rating': 5.0,
                        });
                      });
                      Navigator.pop(modalCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text("Course '$title' created successfully!"),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  },
                  child: const Text('Publish Course', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAddLessonModal(Map<String, dynamic> course) {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add Lesson to ${course['title']}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: 'Lesson Title',
                hintText: 'e.g. Lesson 4: Ampere’s Law & Applications',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: urlCtrl,
              decoration: InputDecoration(
                labelText: 'YouTube Video URL or Video ID',
                hintText: 'https://www.youtube.com/watch?v=...',
                prefixIcon: const Icon(Icons.video_library, color: Colors.red),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                if (titleCtrl.text.trim().isNotEmpty) {
                  setState(() {
                    course['lessons'] = (course['lessons'] as int) + 1;
                  });
                  Navigator.pop(modalCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Lesson '${titleCtrl.text.trim()}' added!"),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: const Text('Save Lesson', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddAnnouncementModal() {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Broadcast Course Announcement',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: 'Announcement Title',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Announcement Message',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                if (titleCtrl.text.trim().isNotEmpty) {
                  setState(() {
                    _announcements.insert(0, {
                      'title': titleCtrl.text.trim(),
                      'date': 'Just now',
                      'course': 'Active Cohorts',
                      'content': bodyCtrl.text.trim(),
                    });
                  });
                  Navigator.pop(modalCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Announcement published to students!')),
                  );
                }
              },
              child: const Text('Post Announcement', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Security Guard Check
    if (user == null || (user.role != 'teacher' && user.role != 'admin')) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                'Access Denied',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red),
              ),
              const SizedBox(height: 8),
              const Text('Instructor credentials required to view this dashboard.'),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  ref.read(authStateProvider.notifier).logout();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                    (route) => false,
                  );
                },
                child: const Text('Back to Login'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.school, size: 22, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              'Teacher Portal',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF4338CA),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, size: 20),
            tooltip: 'Sign Out',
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
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_outlined, size: 20), text: 'Overview'),
            Tab(icon: Icon(Icons.menu_book_outlined, size: 20), text: 'My Courses'),
            Tab(icon: Icon(Icons.assignment_turned_in_outlined, size: 20), text: 'Grading'),
            Tab(icon: Icon(Icons.campaign_outlined, size: 20), text: 'Notices'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: OVERVIEW & STATS
          ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // Welcome Teacher Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4338CA).withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      child: const Icon(Icons.co_present, size: 36, color: Colors.white),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Welcome, ${user.fullName}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            user.institution ?? 'Ethiopian Academic Institution',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          if (user.department != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Specialization: ${user.department}',
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Metrics Row
              Row(
                children: [
                  _buildStatTile('Total Students', '735', Icons.people, Colors.blue),
                  const SizedBox(width: 12),
                  _buildStatTile('Active Courses', '${_myCourses.length}', Icons.book, Colors.teal),
                  const SizedBox(width: 12),
                  _buildStatTile('Submissions', '${_studentSubmissions.length}', Icons.task_alt, Colors.orange),
                ],
              ),
              const SizedBox(height: 24),

              // Quick Actions
              const Text(
                'Instructor Quick Actions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  _buildActionCard(
                    icon: Icons.add_box,
                    title: 'Create Course',
                    subtitle: 'New Curriculum Unit',
                    color: Colors.blue,
                    onTap: _showCreateCourseModal,
                  ),
                  _buildActionCard(
                    icon: Icons.quiz,
                    title: 'Build Quiz',
                    subtitle: 'Automatic AI Grading',
                    color: Colors.orange,
                    onTap: () {
                      _tabController.animateTo(2);
                    },
                  ),
                  _buildActionCard(
                    icon: Icons.upload_file,
                    title: 'Attach Video / PDF',
                    subtitle: 'Upload Learning Media',
                    color: Colors.purple,
                    onTap: () {
                      _tabController.animateTo(1);
                    },
                  ),
                  _buildActionCard(
                    icon: Icons.campaign,
                    title: 'Announcement',
                    subtitle: 'Broadcast to Cohort',
                    color: Colors.redAccent,
                    onTap: _showAddAnnouncementModal,
                  ),
                ],
              ),
            ],
          ),

          // TAB 2: MY COURSES
          ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Active Curricula & Courses', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4338CA),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add Course', style: TextStyle(fontSize: 12)),
                    onPressed: _showCreateCourseModal,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ..._myCourses.map((c) => Card(
                    elevation: 1.5,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4338CA).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.school, color: Color(0xFF4338CA)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c['title'] as String,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      c['level'] as String,
                                      style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${c['students']} Students • ${c['lessons']} Lessons', style: const TextStyle(fontSize: 12)),
                              TextButton.icon(
                                icon: const Icon(Icons.add_circle_outline, size: 16),
                                label: const Text('Add Lesson / Video', style: TextStyle(fontSize: 12)),
                                onPressed: () => _showAddLessonModal(c),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )),
            ],
          ),

          // TAB 3: GRADING & SUBMISSIONS
          ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              const Text('Student Submissions & Exam Grading', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ..._studentSubmissions.map((s) => Card(
                    elevation: 1,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: s['status'] == 'Graded' ? Colors.green.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15),
                        child: Icon(
                          s['status'] == 'Graded' ? Icons.check_circle : Icons.pending,
                          color: s['status'] == 'Graded' ? Colors.green : Colors.orange,
                        ),
                      ),
                      title: Text(s['assignment'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text('${s['studentName']} • ${s['course']} • ${s['submittedAt']}', style: const TextStyle(fontSize: 11)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: s['status'] == 'Graded' ? Colors.green.withValues(alpha: 0.1) : Colors.orange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s['score'] as String,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: s['status'] == 'Graded' ? Colors.green : Colors.orange,
                          ),
                        ),
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Opening submission by ${s['studentName']}')),
                        );
                      },
                    ),
                  )),
            ],
          ),

          // TAB 4: ANNOUNCEMENTS & BROADCASTS
          ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Course Announcements', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4338CA),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    icon: const Icon(Icons.campaign, size: 16),
                    label: const Text('Post', style: TextStyle(fontSize: 12)),
                    onPressed: _showAddAnnouncementModal,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ..._announcements.map((a) => Card(
                    elevation: 1,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(a['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              Text(a['date'] as String, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(a['content'] as String, style: const TextStyle(fontSize: 13, height: 1.35)),
                          const SizedBox(height: 8),
                          Text('Broadcast to: ${a['course']}', style: const TextStyle(fontSize: 11, color: Color(0xFF4338CA), fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  )),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(subtitle, style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
            ],
          ),
        ),
      ),
    );
  }
}
