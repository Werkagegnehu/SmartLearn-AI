import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/features/academic/presentation/school_grading_screen.dart';
import 'package:smartlearn_ai/features/academic/presentation/university_gpa_screen.dart';
import 'package:smartlearn_ai/features/academic/presentation/academic_records_screen.dart';

/// Entry hub: Academic Calculator
/// Replaces the old GpaCalculatorScreen — callers import this via re-export.
class AcademicCalculatorScreen extends ConsumerWidget {
  const AcademicCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppColors.bgDark : AppColors.bgLight;
    final card = dark ? AppColors.cardDark : Colors.white;
    final textSecondary = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: dark ? const Color(0xFF0F172A) : Colors.white,
        elevation: 0,
        title: const Text('Academic Calculator', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.calculate_rounded, color: Colors.white, size: 32),
                    const SizedBox(height: 8),
                    const Text('Academic Calculator', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      'Track school assessments, calculate university GPA, plan your academic targets, and view personal records.',
                      style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                      child: const Text('Personal academic calculation — not an official transcript.', style: TextStyle(color: Colors.white, fontSize: 11, fontStyle: FontStyle.italic)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text('Select Level', style: TextStyle(color: textSecondary, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
              const SizedBox(height: 10),

              // High School card
              _LevelCard(
                icon: Icons.school_rounded,
                gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                title: 'A. High School',
                subtitle: 'Grade 9 & Grade 10 — General',
                detail: 'Subject assessment marks, weighted %, target planner',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SchoolGradingScreen(levelType: 'high_school'))),
              ),
              const SizedBox(height: 12),

              // Preparatory card
              _LevelCard(
                icon: Icons.auto_awesome_rounded,
                gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                title: 'B. Preparatory School',
                subtitle: 'Grade 11 & Grade 12 — Natural / Social Science',
                detail: 'Stream selection, subject assessment marks, target planner',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SchoolGradingScreen(levelType: 'preparatory'))),
              ),
              const SizedBox(height: 12),

              // University card
              _LevelCard(
                icon: Icons.account_balance_rounded,
                gradient: const LinearGradient(colors: [Color(0xFF0891B2), Color(0xFF0E7490)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                title: 'C. University / College',
                subtitle: 'Institution → Faculty → Department → Semester',
                detail: 'Credit-weighted GPA, CGPA trend, GPA target planner',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UniversityGpaScreen())),
              ),
              const SizedBox(height: 20),

              Divider(color: dark ? AppColors.borderDark : AppColors.borderLight),
              const SizedBox(height: 10),

              // Academic Records
              _ActionTile(
                icon: Icons.history_edu_rounded,
                iconColor: AppColors.accent,
                title: 'Academic Records',
                subtitle: 'View, compare, archive and download PDF reports',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AcademicRecordsScreen())),
                dark: dark,
                card: card,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  final IconData icon;
  final LinearGradient gradient;
  final String title, subtitle, detail;
  final VoidCallback onTap;
  const _LevelCard({required this.icon, required this.gradient, required this.title, required this.subtitle, required this.detail, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(detail, style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 11)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
  final VoidCallback onTap;
  final bool dark;
  final Color card;
  const _ActionTile({required this.icon, required this.iconColor, required this.title, required this.subtitle, required this.onTap, required this.dark, required this.card});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(color: iconColor.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(color: dark ? Colors.white : const Color(0xFF0F172A), fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(color: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B), fontSize: 12)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, color: dark ? const Color(0xFF64748B) : const Color(0xFF94A3B8), size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

// Re-export GpaCalculatorScreen as alias so existing callers compile without change
typedef GpaCalculatorScreen = AcademicCalculatorScreen;
