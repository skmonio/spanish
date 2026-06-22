import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spans/app_theme.dart';
import 'package:spans/models/lesson.dart';
import 'package:spans/screens/exercise_screen.dart';

class ResultsScreen extends StatefulWidget {
  final ExerciseSession session;
  const ResultsScreen({super.key, required this.session});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    _saveProgress();
    if (widget.session.stars >= 2) {
      Future.delayed(400.ms, () {
        if (mounted) _confetti.play();
      });
    }
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final lessonId = widget.session.lesson.id;
    final prev = prefs.getInt('score_$lessonId') ?? 0;
    if (widget.session.score > prev) {
      await prefs.setInt('score_$lessonId', widget.session.score);
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final lesson = s.lesson;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                // Scrollable content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        const SizedBox(height: 32),
                        _buildHeader(lesson, s),
                        const SizedBox(height: 28),
                        _buildStars(s.stars),
                        const SizedBox(height: 28),
                        _buildStatsRow(s),
                        const SizedBox(height: 24),
                        _buildMissedList(s),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                // Buttons always pinned at bottom
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: _buildButtons(context, lesson),
                ),
              ],
            ),
          ),
          // Confetti on top
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 30,
              colors: [
                lesson.color,
                AppColors.success,
                AppColors.warning,
                Colors.pink,
                Colors.blue,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(Lesson lesson, ExerciseSession s) {
    final emoji = switch (s.stars) {
      3 => '🏆',
      2 => '🎉',
      1 => '💪',
      _ => '📖',
    };
    final message = switch (s.stars) {
      3 => 'Geweldig gedaan!',
      2 => 'Goed werk!',
      1 => 'Blijven oefenen!',
      _ => 'Probeer het opnieuw!',
    };

    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 64))
            .animate()
            .scale(
                begin: const Offset(0, 0),
                duration: 500.ms,
                curve: Curves.elasticOut),
        const SizedBox(height: 16),
        Text(
          message,
          style: GoogleFonts.nunito(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ).animate(delay: 200.ms).fadeIn().slideY(begin: 0.2, end: 0),
        const SizedBox(height: 6),
        Text(
          lesson.titleDutch,
          style: GoogleFonts.nunito(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: lesson.color,
          ),
        ).animate(delay: 300.ms).fadeIn(),
      ],
    );
  }

  Widget _buildStars(int stars) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (i) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            i < stars ? '⭐' : '☆',
            style: TextStyle(fontSize: i < stars ? 44 : 36),
          )
              .animate(delay: (400 + i * 150).ms)
              .scale(
                begin: const Offset(0, 0),
                duration: 400.ms,
                curve: Curves.elasticOut,
              ),
        );
      }),
    );
  }

  Widget _buildStatsRow(ExerciseSession s) {
    return Row(
      children: [
        _StatBox(
          label: 'Juist',
          value: '${s.correctCount}/${s.totalCards}',
          color: AppColors.success,
          icon: '✅',
        ),
        const SizedBox(width: 12),
        _StatBox(
          label: 'Score',
          value: '${s.score} XP',
          color: AppColors.warning,
          icon: '⚡',
        ),
        const SizedBox(width: 12),
        _StatBox(
          label: 'Streak',
          value: '${s.maxStreak}x',
          color: const Color(0xFF6366F1),
          icon: '✨',
        ),
      ],
    ).animate(delay: 600.ms).fadeIn().slideY(begin: 0.2, end: 0);
  }

  Widget _buildMissedList(ExerciseSession s) {
    final missed = s.results.where((r) => !r.wasCorrect).toList();
    if (missed.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.successLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: AppColors.success.withValues(alpha: 0.4), width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('🎯', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text(
              'Perfect! Alles goed!',
              style: GoogleFonts.nunito(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF166534),
              ),
            ),
          ],
        ),
      ).animate(delay: 700.ms).fadeIn();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Herhalen:',
          style: GoogleFonts.nunito(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.error.withValues(alpha: 0.2),
              width: 1.5,
            ),
          ),
          child: Column(
            children: missed.map((r) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const Text('❌', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.card.spanish,
                        style: GoogleFonts.nunito(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        r.card.primaryAnswer,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.nunito(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    ).animate(delay: 750.ms).fadeIn();
  }

  Widget _buildButtons(BuildContext context, Lesson lesson) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => ExerciseScreen(lesson: lesson),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: lesson.color,
              foregroundColor: Colors.white,
              elevation: 4,
              shadowColor: lesson.color.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              'Opnieuw spelen',
              style: GoogleFonts.nunito(
                  fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            onPressed: () =>
                Navigator.of(context).popUntil((r) => r.isFirst),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: BorderSide(
                  color: AppColors.textSecondary.withValues(alpha: 0.3),
                  width: 1.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: Text(
              'Terug naar huis',
              style: GoogleFonts.nunito(
                  fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final String icon;

  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: color.withValues(alpha: 0.3), width: 1.5),
        ),
        child: Column(
          children: [
            Text(icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.nunito(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.nunito(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
