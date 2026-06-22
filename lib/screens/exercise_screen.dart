import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:spans/app_theme.dart';
import 'package:spans/models/lesson.dart';
import 'package:spans/screens/results_screen.dart';

enum _ExState { question, correct, tryAgain, showAnswer }

class ExerciseScreen extends StatefulWidget {
  final Lesson lesson;
  const ExerciseScreen({super.key, required this.lesson});

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  late ExerciseSession _session;
  _ExState _state = _ExState.question;

  // Cached per-card — set before recordResult increments currentIndex
  int _attemptsThisCard = 0;
  String _correctAnswerToShow = '';
  bool _cardWasCorrect = false;

  int _cardKey = 0;
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _session = ExerciseSession(
      lesson: widget.lesson,
      sourceCards: widget.lesson.cards,
    );
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  // Single entry point for the bottom button
  void _submit() {
    switch (_state) {
      case _ExState.correct:
      case _ExState.showAnswer:
        _recordAndAdvance();
      case _ExState.tryAgain:
        // Clear input, let them try again
        setState(() {
          _state = _ExState.question;
          _controller.clear();
        });
        _focusNode.requestFocus();
      case _ExState.question:
        _checkAnswer();
    }
  }

  void _checkAnswer() {
    final answer = _controller.text.trim();
    if (answer.isEmpty) {
      _focusNode.requestFocus();
      return;
    }

    // Cache the correct answer NOW — before recordResult moves currentIndex
    _correctAnswerToShow = _session.currentCard.primaryAnswer;
    final correct = _session.currentCard.checkAnswer(answer);
    _attemptsThisCard++;

    if (correct) {
      _cardWasCorrect = true;
      HapticFeedback.heavyImpact();
      setState(() => _state = _ExState.correct);
    } else if (_attemptsThisCard >= 3) {
      _cardWasCorrect = false;
      HapticFeedback.vibrate();
      setState(() => _state = _ExState.showAnswer);
    } else {
      HapticFeedback.vibrate();
      setState(() => _state = _ExState.tryAgain);
    }
  }

  // Called only when moving to the next card
  void _recordAndAdvance() {
    _session.recordResult(
      correct: _cardWasCorrect,
      userAnswer: _controller.text.trim(),
    );

    // Reset per-card counters
    _attemptsThisCard = 0;
    _cardWasCorrect = false;
    _correctAnswerToShow = '';

    if (_session.isComplete) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => ResultsScreen(session: _session),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: 400.ms,
        ),
      );
      return;
    }

    setState(() {
      _state = _ExState.question;
      _controller.clear();
      _cardKey++;
    });
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 24),
                    _buildPromptLabel(),
                    const SizedBox(height: 20),
                    _buildSpanishCard(),
                    const SizedBox(height: 24),
                    _buildAnswerInput(),
                    const SizedBox(height: 16),
                    _buildFeedbackBanner(),
                  ],
                ),
              ),
            ),
            _buildBottomButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.close_rounded),
                color: AppColors.textSecondary,
                onPressed: _confirmExit,
              ),
              Expanded(
                child: _ProgressBar(
                  value: _session.progress,
                  color: widget.lesson.color,
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 48, right: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_session.currentIndex}/${_session.totalCards}',
                  style: GoogleFonts.nunito(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${_session.score} XP',
                  style: GoogleFonts.nunito(
                    fontSize: 13,
                    color: widget.lesson.color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromptLabel() {
    return Text(
      'Vertaal naar het Nederlands',
      style: GoogleFonts.nunito(
        fontSize: 15,
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _buildSpanishCard() {
    final Color bg = switch (_state) {
      _ExState.correct => AppColors.successLight,
      _ExState.tryAgain || _ExState.showAnswer => AppColors.errorLight,
      _ExState.question => Colors.white,
    };
    final Color border = switch (_state) {
      _ExState.correct => AppColors.success,
      _ExState.tryAgain || _ExState.showAnswer => AppColors.error,
      _ExState.question => widget.lesson.color.withValues(alpha: 0.3),
    };

    Widget card = AnimatedContainer(
      duration: 300.ms,
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(
            color: widget.lesson.color.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          if (_state == _ExState.correct)
            const Text('✅', style: TextStyle(fontSize: 32))
                .animate()
                .scale(
                    begin: const Offset(0, 0), curve: Curves.elasticOut),
          if (_state == _ExState.showAnswer)
            const Text('❌', style: TextStyle(fontSize: 32))
                .animate()
                .scale(
                    begin: const Offset(0, 0), curve: Curves.elasticOut),
          if (_state == _ExState.tryAgain)
            Text(
              'Poging $_attemptsThisCard / 3',
              style: GoogleFonts.nunito(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.error,
              ),
            ).animate().fadeIn(),
          if (_state != _ExState.question) const SizedBox(height: 8),
          Text(
            _session.currentCard.spanish,
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.3,
            ),
          ),
        ],
      ),
    );

    if (_state == _ExState.tryAgain || _state == _ExState.showAnswer) {
      card = card
          .animate(
              key: ValueKey('wrong_${_cardKey}_$_attemptsThisCard'))
          .shake(hz: 5, duration: 500.ms, curve: Curves.easeInOut);
    } else if (_state == _ExState.correct) {
      card = card
          .animate(key: ValueKey('correct_$_cardKey'))
          .scale(
            begin: const Offset(1, 1),
            end: const Offset(1.03, 1.03),
            duration: 150.ms,
          )
          .then()
          .scale(
            begin: const Offset(1.03, 1.03),
            end: const Offset(1, 1),
            duration: 150.ms,
          );
    } else {
      card = card
          .animate(key: ValueKey('q_$_cardKey'))
          .fadeIn(duration: 300.ms)
          .slideY(
              begin: 0.08,
              end: 0,
              duration: 300.ms,
              curve: Curves.easeOut);
    }

    return card;
  }

  Widget _buildAnswerInput() {
    final Color borderColor = switch (_state) {
      _ExState.correct => AppColors.success,
      _ExState.tryAgain || _ExState.showAnswer => AppColors.error,
      _ExState.question => AppColors.primary.withValues(alpha: 0.4),
    };
    final Color fill = switch (_state) {
      _ExState.correct => AppColors.successLight,
      _ExState.tryAgain || _ExState.showAnswer => AppColors.errorLight,
      _ExState.question => Colors.white,
    };

    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: _state == _ExState.question,
      onSubmitted: (_) => _submit(),
      textCapitalization: TextCapitalization.sentences,
      style: GoogleFonts.nunito(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'Type de vertaling...',
        hintStyle: GoogleFonts.nunito(
          fontSize: 16,
          color: AppColors.textSecondary.withValues(alpha: 0.6),
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: fill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.primary, width: 2.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor, width: 2),
        ),
      ),
    );
  }

  Widget _buildFeedbackBanner() {
    switch (_state) {
      case _ExState.question:
        return const SizedBox.shrink();

      case _ExState.correct:
        return Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.successLight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppColors.success.withValues(alpha: 0.5),
                width: 1.5),
          ),
          child: Row(
            children: [
              const Text('🎉', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Text(
                'Goed gedaan!',
                style: GoogleFonts.nunito(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF166534),
                ),
              ),
              const Spacer(),
              Text(
                '+10 XP',
                style: GoogleFonts.nunito(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.2, end: 0);

      case _ExState.tryAgain:
        final remaining = 3 - _attemptsThisCard;
        return Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.5),
                width: 1.5),
          ),
          child: Row(
            children: [
              const Text('⚠️', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  remaining == 1
                      ? 'Bijna! Dit is je laatste poging'
                      : 'Onjuist — probeer het opnieuw',
                  style: GoogleFonts.nunito(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.2, end: 0);

      case _ExState.showAnswer:
        return Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.errorLight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppColors.error.withValues(alpha: 0.5),
                width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Het juiste antwoord:',
                style: GoogleFonts.nunito(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF991B1B),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _correctAnswerToShow,
                style: GoogleFonts.nunito(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.2, end: 0);
    }
  }

  Widget _buildBottomButton() {
    final (String label, Color color) = switch (_state) {
      _ExState.question => ('Controleer antwoord', widget.lesson.color),
      _ExState.correct => ('✓  Volgende', AppColors.success),
      _ExState.tryAgain => ('Probeer opnieuw', AppColors.warning),
      _ExState.showAnswer => ('Volgende', AppColors.error),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            elevation: 4,
            shadowColor: color.withValues(alpha: 0.4),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          child: Text(
            label,
            style: GoogleFonts.nunito(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Les verlaten?',
            style: GoogleFonts.nunito(fontWeight: FontWeight.w800)),
        content: Text('Je voortgang in deze les gaat verloren.',
            style: GoogleFonts.nunito()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Annuleren',
                style:
                    GoogleFonts.nunito(fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Verlaten',
                style: GoogleFonts.nunito(
                    fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
    if (shouldExit == true && mounted) Navigator.pop(context);
  }
}

class _ProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  const _ProgressBar({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) => Container(
        height: 10,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: 600.ms,
            curve: Curves.easeOut,
            width: constraints.maxWidth * value,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: [color, color.withValues(alpha: 0.7)]),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }
}
