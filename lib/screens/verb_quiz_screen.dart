import 'dart:math';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spans/app_theme.dart';
import 'package:spans/data/verbs.dart';
import 'package:spans/models/verb.dart';

enum _QuizState { question, correct, tryAgain, showAnswer, results }

class VerbQuizScreen extends StatefulWidget {
  final List<ConjugationSentence> sentences;
  final Verb? verb; // null if mega quiz
  final bool isMegaQuiz;

  const VerbQuizScreen({
    super.key,
    required this.sentences,
    this.verb,
    this.isMegaQuiz = false,
  });

  @override
  State<VerbQuizScreen> createState() => _VerbQuizScreenState();
}

class _VerbQuizScreenState extends State<VerbQuizScreen> {
  late ConfettiController _confetti;
  late List<ConjugationSentence> _quizSentences;
  
  _QuizState _state = _QuizState.question;
  int _currentIndex = 0;
  int _score = 0;
  int _streak = 0;
  int _maxStreak = 0;

  // Question-specific tracking
  int _attemptsThisCard = 0;
  bool _cardWasCorrect = false;
  final List<bool> _questionCorrectness = [];
  final List<String> _userAnswers = [];
  
  int _shakeKey = 0;
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3));
    
    // Prepare sentences
    final list = List<ConjugationSentence>.from(widget.sentences)..shuffle(Random());
    if (widget.isMegaQuiz) {
      _quizSentences = list.take(20).toList();
    } else {
      _quizSentences = list;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _confetti.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  int get _totalQuestions => _quizSentences.length;
  double get _progress => _totalQuestions == 0 ? 0.0 : _currentIndex / _totalQuestions;
  
  int get _correctCount => _questionCorrectness.where((c) => c).length;
  int get _xpEarned => _correctCount * 10 + (_correctCount == _totalQuestions ? 20 : 0);

  int get _stars {
    if (_totalQuestions == 0) return 0;
    final ratio = _correctCount / _totalQuestions;
    if (ratio >= 0.9) return 3;
    if (ratio >= 0.6) return 2;
    if (ratio > 0) return 1;
    return 0;
  }

  void _insertChar(String char) {
    if (_state != _QuizState.question) return;
    
    final text = _controller.text;
    final selection = _controller.selection;
    
    int start = selection.isValid ? selection.start : text.length;
    int end = selection.isValid ? selection.end : text.length;
    
    final newText = text.replaceRange(start, end, char);
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + char.length),
    );
    
    _focusNode.requestFocus();
  }

  bool _isAnswerCorrect(String userVal, String correctVal) {
    final correct = correctVal.toLowerCase().trim();
    final userNormalized = userVal.toLowerCase().trim();

    if (userNormalized == correct) return true;

    // For reflexive verbs accept the form without the reflexive pronoun
    final verbInfinitive = _quizSentences[_currentIndex].verbInfinitive;
    final matchingVerbs = allVerbs.where((v) => v.infinitive == verbInfinitive);
    if (matchingVerbs.isNotEmpty &&
        matchingVerbs.first.type.toLowerCase().contains('reflex')) {
      final parts = correct.split(' ');
      if (parts.length > 1 && userNormalized == parts.last) return true;
    }
    return false;
  }

  void _submit() {
    switch (_state) {
      case _QuizState.correct:
      case _QuizState.showAnswer:
        _advance();
      case _QuizState.tryAgain:
        setState(() {
          _state = _QuizState.question;
          _controller.clear();
        });
        _focusNode.requestFocus();
      case _QuizState.question:
        _checkAnswer();
      case _QuizState.results:
        Navigator.pop(context);
    }
  }

  void _checkAnswer() {
    final answer = _controller.text.trim();
    if (answer.isEmpty) {
      _focusNode.requestFocus();
      return;
    }

    final currentSentence = _quizSentences[_currentIndex];
    final correct = _isAnswerCorrect(answer, currentSentence.correctConjugation);
    _attemptsThisCard++;

    if (correct) {
      _cardWasCorrect = true;
      _streak++;
      if (_streak > _maxStreak) _maxStreak = _streak;
      _score += 10;
      HapticFeedback.heavyImpact();
      setState(() => _state = _QuizState.correct);
    } else if (_attemptsThisCard >= 3) {
      _cardWasCorrect = false;
      _streak = 0;
      HapticFeedback.vibrate();
      setState(() => _state = _QuizState.showAnswer);
    } else {
      HapticFeedback.vibrate();
      setState(() {
        _state = _QuizState.tryAgain;
        _shakeKey++;
      });
    }
  }

  void _advance() {
    _questionCorrectness.add(_cardWasCorrect);
    _userAnswers.add(_controller.text.trim());

    // Reset question specific data
    _attemptsThisCard = 0;
    _cardWasCorrect = false;

    if (_currentIndex + 1 >= _totalQuestions) {
      // Complete! Show results
      setState(() {
        _currentIndex = _totalQuestions; // set progress bar to full
        _state = _QuizState.results;
      });
      _saveProgress();
      if (_stars >= 2) {
        Future.delayed(300.ms, () {
          if (mounted) _confetti.play();
        });
      }
      return;
    }

    setState(() {
      _currentIndex++;
      _state = _QuizState.question;
      _controller.clear();
    });
    _focusNode.requestFocus();
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Save score
    if (widget.isMegaQuiz) {
      final prev = prefs.getInt('score_mega_quiz') ?? 0;
      if (_xpEarned > prev) {
        await prefs.setInt('score_mega_quiz', _xpEarned);
      }
    } else if (widget.verb != null) {
      final key = 'score_quiz_${widget.verb!.id}';
      final prev = prefs.getInt(key) ?? 0;
      if (_xpEarned > prev) {
        await prefs.setInt(key, _xpEarned);
      }
    }

    // Save streak
    final lastPlayed = prefs.getString('last_played_date') ?? '';
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (lastPlayed != today) {
      final currentStreak = prefs.getInt('streak') ?? 0;
      await prefs.setInt('streak', currentStreak + 1);
      await prefs.setString('last_played_date', today);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color accentColor = widget.verb != null
        ? AppColors.lessonColors[allVerbs.indexOf(widget.verb!) % AppColors.lessonColors.length]
        : const Color(0xFFEC4899);

    if (_state == _QuizState.results) {
      return _buildResultsView(accentColor);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(accentColor),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        const SizedBox(height: 24),
                        _buildPromptLabel(),
                        const SizedBox(height: 20),
                        _buildSentenceCard(accentColor),
                        const SizedBox(height: 24),
                        _buildAnswerInput(accentColor),
                        const SizedBox(height: 16),
                        _buildFeedbackBanner(),
                      ],
                    ),
                  ),
                ),
                _buildAccentBar(),
                _buildBottomButton(accentColor),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(Color accentColor) {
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
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progress,
                    backgroundColor: accentColor.withOpacity(0.15),
                    valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                    minHeight: 10,
                  ),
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
                  '${_currentIndex + 1}/$_totalQuestions',
                  style: GoogleFonts.nunito(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$_score XP',
                  style: GoogleFonts.nunito(
                    fontSize: 13,
                    color: accentColor,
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
      'Typ de juiste werkwoordsvorm',
      style: GoogleFonts.nunito(
        fontSize: 15,
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _buildSentenceCard(Color accentColor) {
    final currentSentence = _quizSentences[_currentIndex];
    
    final Color bg = switch (_state) {
      _QuizState.correct => AppColors.successLight,
      _QuizState.tryAgain || _QuizState.showAnswer => AppColors.errorLight,
      _QuizState.question => Colors.white,
      _ => Colors.white,
    };
    final Color border = switch (_state) {
      _QuizState.correct => AppColors.success,
      _QuizState.tryAgain || _QuizState.showAnswer => AppColors.error,
      _QuizState.question => accentColor.withOpacity(0.2),
      _ => accentColor.withOpacity(0.2),
    };

    Widget card = AnimatedContainer(
      duration: 300.ms,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          if (_state == _QuizState.correct)
            const Text('✅', style: TextStyle(fontSize: 32)).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut),
          if (_state == _QuizState.showAnswer)
            const Text('❌', style: TextStyle(fontSize: 32)).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut),
          if (_state == _QuizState.tryAgain)
            Text(
              'Poging $_attemptsThisCard / 3',
              style: GoogleFonts.nunito(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.error,
              ),
            ).animate().fadeIn(),
          if (_state != _QuizState.question) const SizedBox(height: 8),
          
          // Verb highlight bubble
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'werkwoord: ${currentSentence.verbInfinitive}',
              style: GoogleFonts.nunito(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // Sentence display
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.nunito(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
              children: [
                TextSpan(text: currentSentence.sentenceBefore),
                TextSpan(
                  text: ' _____ ',
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.w900,
                    decoration: TextDecoration.underline,
                  ),
                ),
                TextSpan(text: currentSentence.sentenceAfter),
              ],
            ),
          ),
          const SizedBox(height: 12),
          
          // Translation
          Text(
            'Betekenis: ${currentSentence.translationDutch}',
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: 14,
              color: AppColors.textSecondary,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (_state == _QuizState.tryAgain || _state == _QuizState.showAnswer) {
      card = card
          .animate(key: ValueKey('wrong_${_currentIndex}_$_shakeKey'))
          .shake(hz: 5, duration: 450.ms, curve: Curves.easeInOut);
    } else if (_state == _QuizState.correct) {
      card = card.animate(key: ValueKey('correct_$_currentIndex')).scale(
            begin: const Offset(1, 1),
            end: const Offset(1.02, 1.02),
            duration: 150.ms,
          ).then().scale(
            begin: const Offset(1.02, 1.02),
            end: const Offset(1, 1),
            duration: 150.ms,
          );
    } else {
      card = card
          .animate(key: ValueKey('q_$_currentIndex'))
          .fadeIn(duration: 300.ms)
          .slideY(begin: 0.08, end: 0, duration: 300.ms, curve: Curves.easeOut);
    }

    return card;
  }

  Widget _buildAnswerInput(Color accentColor) {
    final Color borderColor = switch (_state) {
      _QuizState.correct => AppColors.success,
      _QuizState.tryAgain || _QuizState.showAnswer => AppColors.error,
      _QuizState.question => accentColor.withOpacity(0.3),
      _ => accentColor.withOpacity(0.3),
    };
    final Color fill = switch (_state) {
      _QuizState.correct => AppColors.successLight,
      _QuizState.tryAgain || _QuizState.showAnswer => AppColors.errorLight,
      _QuizState.question => Colors.white,
      _ => Colors.white,
    };

    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: _state == _QuizState.question,
      onSubmitted: (_) => _submit(),
      textCapitalization: TextCapitalization.none,
      autocorrect: false,
      enableSuggestions: false,
      style: GoogleFonts.nunito(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'Type de Spaanse vervoeging...',
        hintStyle: GoogleFonts.nunito(
          fontSize: 15,
          color: AppColors.textSecondary.withOpacity(0.5),
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
      case _QuizState.question:
        return const SizedBox.shrink();

      case _QuizState.correct:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.successLight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.success.withOpacity(0.4), width: 1.5),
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

      case _QuizState.tryAgain:
        final remaining = 3 - _attemptsThisCard;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.warning.withOpacity(0.4), width: 1.5),
          ),
          child: Row(
            children: [
              const Text('⚠️', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  remaining == 1 ? 'Bijna! Dit is je laatste poging' : 'Onjuist — probeer het opnieuw',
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

      case _QuizState.showAnswer:
        final sentence = _quizSentences[_currentIndex];
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.errorLight,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.error.withOpacity(0.4), width: 1.5),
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
                sentence.correctConjugation,
                style: GoogleFonts.nunito(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.2, end: 0);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildAccentBar() {
    if (_state != _QuizState.question) return const SizedBox.shrink();
    final chars = ['á', 'é', 'í', 'ó', 'ú', 'ñ'];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.withOpacity(0.12))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: chars.map((char) {
          return SizedBox(
            width: 44,
            height: 44,
            child: ElevatedButton(
              onPressed: () => _insertChar(char),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.background,
                foregroundColor: AppColors.textPrimary,
                elevation: 0,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: AppColors.primary.withOpacity(0.1)),
                ),
              ),
              child: Text(
                char,
                style: GoogleFonts.nunito(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBottomButton(Color accentColor) {
    final (String label, Color color) = switch (_state) {
      _QuizState.question => ('Controleer', accentColor),
      _QuizState.correct => ('✓  Volgende', AppColors.success),
      _QuizState.tryAgain => ('Probeer opnieuw', AppColors.warning),
      _QuizState.showAnswer => ('Volgende', AppColors.error),
      _ => ('Sluiten', accentColor),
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
            shadowColor: color.withOpacity(0.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Text(
            label,
            style: GoogleFonts.nunito(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultsView(Color accentColor) {
    final emoji = switch (_stars) {
      3 => '🏆',
      2 => '🎉',
      1 => '💪',
      _ => '📖',
    };
    final message = switch (_stars) {
      3 => 'Uitmuntend!',
      2 => 'Goed gedaan!',
      1 => 'Goed geprobeerd!',
      _ => 'Blijf oefenen!',
    };

    final titleText = widget.isMegaQuiz
        ? 'Mega Conjugatie Quiz'
        : '${widget.verb!.infinitive} Quiz';

    // Identify missed questions
    final List<Map<String, dynamic>> missedSentences = [];
    for (int i = 0; i < _totalQuestions; i++) {
      if (!_questionCorrectness[i]) {
        missedSentences.add({
          'sentence': _quizSentences[i],
          'userAnswer': _userAnswers[i],
        });
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        const SizedBox(height: 32),
                        // Celebration Header
                        Text(emoji, style: const TextStyle(fontSize: 64))
                            .animate()
                            .scale(begin: const Offset(0, 0), duration: 500.ms, curve: Curves.elasticOut),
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
                        const SizedBox(height: 4),
                        Text(
                          titleText,
                          style: GoogleFonts.nunito(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: accentColor,
                          ),
                        ).animate(delay: 300.ms).fadeIn(),
                        const SizedBox(height: 28),
                        
                        // Stars Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(3, (i) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                i < _stars ? '⭐' : '☆',
                                style: TextStyle(fontSize: i < _stars ? 44 : 36),
                              ).animate(delay: (400 + i * 150).ms).scale(
                                    begin: const Offset(0, 0),
                                    duration: 400.ms,
                                    curve: Curves.elasticOut,
                                  ),
                            );
                          }),
                        ),
                        const SizedBox(height: 28),
                        
                        // Statistics Row
                        Row(
                          children: [
                            _buildStatBox(
                              label: 'Juist',
                              value: '$_correctCount/$_totalQuestions',
                              color: AppColors.success,
                              icon: '✅',
                            ),
                            const SizedBox(width: 12),
                            _buildStatBox(
                              label: 'Score',
                              value: '$_xpEarned XP',
                              color: AppColors.warning,
                              icon: '⚡',
                            ),
                            const SizedBox(width: 12),
                            _buildStatBox(
                              label: 'Best',
                              value: '${_maxStreak}x',
                              color: Colors.indigo,
                              icon: '🔥',
                            ),
                          ],
                        ).animate(delay: 600.ms).fadeIn().slideY(begin: 0.2, end: 0),
                        const SizedBox(height: 28),
                        
                        // Missed review
                        if (missedSentences.isNotEmpty) ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Herhaling:',
                              style: GoogleFonts.nunito(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.error.withOpacity(0.15)),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.textPrimary.withOpacity(0.02),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: missedSentences.map((data) {
                                final sentence = data['sentence'] as ConjugationSentence;
                                final userAns = data['userAnswer'] as String;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(top: 2),
                                        child: Text('❌', style: TextStyle(fontSize: 12)),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            RichText(
                                              text: TextSpan(
                                                style: GoogleFonts.nunito(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.textPrimary,
                                                ),
                                                children: [
                                                  TextSpan(text: sentence.sentenceBefore),
                                                  TextSpan(
                                                    text: sentence.correctConjugation,
                                                    style: const TextStyle(color: AppColors.success),
                                                  ),
                                                  TextSpan(text: sentence.sentenceAfter),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Jouw antwoord: "$userAns" · Betekenis: "${sentence.translationDutch}"',
                                              style: GoogleFonts.nunito(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ).animate(delay: 700.ms).fadeIn(),
                        ] else ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                            decoration: BoxDecoration(
                              color: AppColors.successLight,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.success.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('🎯', style: TextStyle(fontSize: 22)),
                                const SizedBox(width: 10),
                                Text(
                                  'Foutloze score! Alles perfect!',
                                  style: GoogleFonts.nunito(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF166534),
                                  ),
                                ),
                              ],
                            ),
                          ).animate(delay: 700.ms).fadeIn().scale(curve: Curves.elasticOut),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                        elevation: 3,
                        shadowColor: accentColor.withOpacity(0.3),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text(
                        'Doorgaan naar huis',
                        style: GoogleFonts.nunito(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 35,
              colors: [accentColor, AppColors.success, AppColors.warning, Colors.teal],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String label,
    required String value,
    required Color color,
    required String icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.25), width: 1.5),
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

  Future<void> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Quiz verlaten?', style: GoogleFonts.nunito(fontWeight: FontWeight.w800)),
        content: Text('Je voortgang in deze quiz gaat verloren.', style: GoogleFonts.nunito()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Annuleren', style: GoogleFonts.nunito(fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text('Verlaten', style: GoogleFonts.nunito(fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
    if (shouldExit == true && mounted) Navigator.pop(context);
  }
}
