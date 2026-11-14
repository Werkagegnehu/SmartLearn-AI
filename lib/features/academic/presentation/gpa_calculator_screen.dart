import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/features/academic/data/academic_repository.dart';

class GpaCalculatorScreen extends ConsumerStatefulWidget {
  const GpaCalculatorScreen({super.key});

  @override
  ConsumerState<GpaCalculatorScreen> createState() => _GpaCalculatorScreenState();
}

class _GpaCalculatorScreenState extends ConsumerState<GpaCalculatorScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Semester Calculator state
  final _semNameController = TextEditingController(text: 'Fall 2025');
  final List<CourseGradeItem> _courseItems = [
    CourseGradeItem(courseCode: 'CS301', courseName: 'Data Structures', creditHours: 4.0, letterGrade: 'A'),
    CourseGradeItem(courseCode: 'CS302', courseName: 'Computer Architecture', creditHours: 3.0, letterGrade: 'B+'),
  ];

  // What-If Calculator state
  final _currentCgpaCtrl = TextEditingController(text: '3.50');
  final _completedCreditsCtrl = TextEditingController(text: '60.0');
  final _targetCgpaCtrl = TextEditingController(text: '3.75');
  final _remainingCreditsCtrl = TextEditingController(text: '60.0');
  WhatIfResultModel? _whatIfResult;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showAddCourseDialog() {
    final codeCtrl = TextEditingController(text: 'CS${300 + _courseItems.length + 1}');
    final nameCtrl = TextEditingController(text: 'Course ${_courseItems.length + 1}');
    double credits = 3.0;
    String selectedGrade = 'A';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add Course to Semester'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(labelText: 'Course Code (e.g. CS201)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Course Name'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Credit Hours:'),
                    const SizedBox(width: 12),
                    DropdownButton<double>(
                      value: credits,
                      items: [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
                          .map((c) => DropdownMenuItem(value: c, child: Text('$c Cr')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => credits = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Letter Grade:'),
                    const SizedBox(width: 12),
                    DropdownButton<String>(
                      value: selectedGrade,
                      items: ['A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'D', 'F']
                          .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedGrade = v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (codeCtrl.text.isNotEmpty && nameCtrl.text.isNotEmpty) {
                  setState(() {
                    _courseItems.add(CourseGradeItem(
                      courseCode: codeCtrl.text.trim(),
                      courseName: nameCtrl.text.trim(),
                      creditHours: credits,
                      letterGrade: selectedGrade,
                    ));
                  });
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Add Course'),
            ),
          ],
        ),
      ),
    );
  }

  void _saveSemesterRecord() async {
    if (_courseItems.isEmpty) return;
    try {
      await ref.read(academicRepositoryProvider).saveSemester(
            semesterName: _semNameController.text.trim().isEmpty ? 'Semester' : _semNameController.text.trim(),
            academicYear: '2025/2026',
            courses: _courseItems,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 Semester successfully recorded into your academic history!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save semester: $e')),
        );
      }
    }
  }

  void _calculateWhatIf() async {
    final curCgpa = double.tryParse(_currentCgpaCtrl.text) ?? 3.5;
    final compCredits = double.tryParse(_completedCreditsCtrl.text) ?? 60.0;
    final targCgpa = double.tryParse(_targetCgpaCtrl.text) ?? 3.75;
    final remCredits = double.tryParse(_remainingCreditsCtrl.text) ?? 60.0;

    final result = await ref.read(academicRepositoryProvider).calculateWhatIf(
          currentCgpa: curCgpa,
          completedCredits: compCredits,
          targetCgpa: targCgpa,
          remainingCredits: remCredits,
        );

    setState(() {
      _whatIfResult = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GPA & Grade Calculator'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.calculate), text: 'Semester GPA'),
            Tab(icon: Icon(Icons.auto_graph), text: 'Target "What-If"'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSemesterCalculatorTab(),
          _buildWhatIfCalculatorTab(),
        ],
      ),
    );
  }

  Widget _buildSemesterCalculatorTab() {
    double totalPoints = 0.0;
    double totalCredits = 0.0;
    for (var item in _courseItems) {
      double gp = _getGradePoint(item.letterGrade);
      totalPoints += (gp * item.creditHours);
      totalCredits += item.creditHours;
    }
    double calculatedGpa = totalCredits > 0 ? (totalPoints / totalCredits) : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // GPA Display Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.secondary]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Text('Calculated Semester GPA', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                Text(
                  calculatedGpa.toStringAsFixed(2),
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                ),
                Text('Total Credit Hours: $totalCredits', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(height: 20),

          TextField(
            controller: _semNameController,
            decoration: const InputDecoration(labelText: 'Semester Name (e.g. Fall 2025)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Course Grades', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add Course'),
                onPressed: _showAddCourseDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),

          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _courseItems.length,
            itemBuilder: (context, idx) {
              final item = _courseItems[idx];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${item.courseCode} - ${item.courseName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      Text('${item.creditHours} Credits', style: const TextStyle(color: Colors.grey)),
                      const SizedBox(width: 12),
                      Chip(label: Text(item.letterGrade), backgroundColor: Colors.indigo.withValues(alpha: 0.1)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => setState(() => _courseItems.removeAt(idx)),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.save_alt),
            label: const Text('Save Semester to Academic Record'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: _saveSemesterRecord,
          ),
        ],
      ),
    );
  }

  Widget _buildWhatIfCalculatorTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Target CGPA "What-If" Planner',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text('Calculate the exact GPA required over remaining credits to achieve your target graduation CGPA.'),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _currentCgpaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Current CGPA', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _completedCreditsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Completed Credits', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _targetCgpaCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Target CGPA', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _remainingCreditsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Remaining Credits', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          ElevatedButton.icon(
            icon: const Icon(Icons.auto_graph),
            label: const Text('Calculate Required GPA'),
            onPressed: _calculateWhatIf,
          ),
          const SizedBox(height: 24),

          if (_whatIfResult != null)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _whatIfResult!.isAchievable ? Colors.indigo.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _whatIfResult!.isAchievable ? Colors.indigo : Colors.red, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(_whatIfResult!.isAchievable ? Icons.stars : Icons.warning, color: _whatIfResult!.isAchievable ? Colors.indigo : Colors.red),
                      const SizedBox(width: 8),
                      Text(
                        _whatIfResult!.isAchievable ? 'Target Is Achievable!' : 'Target Unachievable',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _whatIfResult!.isAchievable ? Colors.indigo : Colors.red),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Required Average GPA: ${_whatIfResult!.requiredGpa}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(_whatIfResult!.explanation, style: const TextStyle(fontSize: 14)),
                ],
              ),
            ),
          const SizedBox(height: 24),

          // Ethiopian University Graduation Honors Guide Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.workspace_premium, color: Colors.amber),
                      SizedBox(width: 8),
                      Text('Ethiopian University Graduation Honors', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  ),
                  const Divider(height: 20),
                  _buildHonorsRow('Very Great Distinction', 'CGPA ≥ 3.80', Colors.purple),
                  _buildHonorsRow('Great Distinction', 'CGPA 3.75 – 3.79', Colors.indigo),
                  _buildHonorsRow('Distinction', 'CGPA 3.50 – 3.74', Colors.blue),
                  _buildHonorsRow('Pass / Good Standing', 'CGPA ≥ 2.00', Colors.green),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHonorsRow(String title, String criteria, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontSize: 13)),
            ],
          ),
          Text(criteria, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
        ],
      ),
    );
  }

  double _getGradePoint(String letter) {
    switch (letter.toUpperCase()) {
      case 'A+':
      case 'A': return 4.0;
      case 'A-': return 3.75;
      case 'B+': return 3.5;
      case 'B': return 3.0;
      case 'B-': return 2.75;
      case 'C+': return 2.5;
      case 'C': return 2.0;
      case 'D': return 1.0;
      default: return 0.0;
    }
  }
}
