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

  void _addCourseRow() {
    setState(() {
      _courseItems.add(CourseGradeItem(
        courseCode: 'CS${300 + _courseItems.length + 1}',
        courseName: 'New Course',
        creditHours: 3.0,
        letterGrade: 'A',
      ));
    });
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
                onPressed: _addCourseRow,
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
