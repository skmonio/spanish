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

class VerbTableScreen extends StatefulWidget {
  final Verb verb;

  const VerbTableScreen({super.key, required this.verb});

  @override
  State<VerbTableScreen> createState() => _VerbTableScreenState();
}

class _VerbTableScreenState extends State<VerbTableScreen> {
  late ConfettiController _confetti;
  final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  final Set<int> _prefilledIndices = {};
  
  int _focusedIndex = -1;
  bool _checked = false;
  bool _allCorrect = false;
  Map<int, bool> _validationResults = {};
  int _shakeKey = 0;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    
    // Track which field has focus to insert accents
    for (int i = 0; i < 6; i++) {
      _focusNodes[i].addListener(() {
        if (_focusNodes[i].hasFocus) {
          setState(() {
            _focusedIndex = i;
          });
        }
      });
    }

    _selectPrefilledCells();
  }

  void _selectPrefilledCells() {
    final rand = Random();
    // Prefill exactly 2 distinct rows
    while (_prefilledIndices.length < 2) {
      _prefilledIndices.add(rand.nextInt(6));
    }

    for (final index in _prefilledIndices) {
      final pronounKey = subjectPronouns[index].key;
      _controllers[index].text = widget.verb.getConjugation(pronounKey);
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _insertChar(String char) {
    if (_focusedIndex == -1 || _prefilledIndices.contains(_focusedIndex)) return;
    
    final controller = _controllers[_focusedIndex];
    final text = controller.text;
    final selection = controller.selection;
    
    int start = selection.isValid ? selection.start : text.length;
    int end = selection.isValid ? selection.end : text.length;
    
    final newText = text.replaceRange(start, end, char);
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start + char.length),
    );
    
    _focusNodes[_focusedIndex].requestFocus();
  }

  bool _isAnswerCorrect(int index, String userVal) {
    final correct = widget.verb.getConjugation(subjectPronouns[index].key).toLowerCase().trim();
    final userNormalized = userVal.toLowerCase().trim();
    
    if (userNormalized == correct) return true;

    // For reflexive verbs like 'llamarse', accept both with/without reflexive pronoun (e.g. 'me llamo' and 'llamo')
    if (widget.verb.type.toLowerCase().contains('reflex')) {
      final parts = correct.split(' ');
      if (parts.length > 1) {
        final verbOnly = parts.last;
        if (userNormalized == verbOnly) return true;
      }
    }
    return false;
  }

  void _checkAnswers() {
    // Hide keyboard
    FocusScope.of(context).unfocus();

    bool hasError = false;
    final results = <int, bool>{};

    for (int i = 0; i < 6; i++) {
      if (_prefilledIndices.contains(i)) {
        results[i] = true;
        continue;
      }

      final userVal = _controllers[i].text;
      final correct = _isAnswerCorrect(i, userVal);
      results[i] = correct;
      if (!correct) {
        hasError = true;
      }
    }

    setState(() {
      _validationResults = results;
      _checked = true;
      _allCorrect = !hasError;
      if (hasError) {
        _shakeKey++;
        HapticFeedback.vibrate();
      } else {
        HapticFeedback.heavyImpact();
        _confetti.play();
        _saveProgress();
      }
    });
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final currentBest = prefs.getInt('score_table_${widget.verb.id}') ?? 0;
    // XP calculation: 10 XP for each filled cell (4 cells = 40 XP) + 10 XP bonus for perfect score = 50 XP
    const earnedXp = 50;
    if (earnedXp > currentBest) {
      await prefs.setInt('score_table_${widget.verb.id}', earnedXp);
    }
    
    // Update general streak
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
    // Determine the border color for the card container
    final Color accentColor = AppColors.lessonColors[allVerbs.indexOf(widget.verb) % AppColors.lessonColors.length];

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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        _buildVerbHeader(accentColor),
                        const SizedBox(height: 20),
                        _buildConjugationTable(accentColor),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
                _buildAccentBar(),
                _buildBottomButton(accentColor),
              ],
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 25,
              colors: [accentColor, AppColors.success, AppColors.warning, Colors.blue],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            color: AppColors.textSecondary,
            onPressed: () {
              if (_checked && !_allCorrect) {
                Navigator.pop(context);
              } else {
                _confirmExit();
              }
            },
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _allCorrect ? 1.0 : (_checked ? 0.5 : 0.2),
                backgroundColor: accentColor.withOpacity(0.15),
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                minHeight: 10,
              ),
            ),
          ),
          const SizedBox(width: 48), // visually balances the back button
        ],
      ),
    );
  }

  Widget _buildVerbHeader(Color accentColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withOpacity(0.2), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              widget.verb.emoji,
              style: const TextStyle(fontSize: 32),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.verb.infinitive,
                  style: GoogleFonts.nunito(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${widget.verb.translationDutch} · ${widget.verb.type}',
                  style: GoogleFonts.nunito(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConjugationTable(Color accentColor) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primary.withOpacity(0.08), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.06),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    'Voornaamwoord',
                    style: GoogleFonts.nunito(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Text(
                    'Vervoeging',
                    style: GoogleFonts.nunito(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Table Rows
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 6,
            separatorBuilder: (_, __) => Divider(color: Colors.grey.withOpacity(0.12), height: 1),
            itemBuilder: (context, index) {
              final pronoun = subjectPronouns[index];
              final isPrefilled = _prefilledIndices.contains(index);
              final isCorrect = _validationResults[index] ?? false;
              
              return _buildRow(index, pronoun, isPrefilled, isCorrect, accentColor);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRow(int index, SubjectPronoun pronoun, bool isPrefilled, bool isCorrect, Color accentColor) {
    // Determine styles based on verification state
    Color cellBg = Colors.transparent;
    Color borderCol = Colors.grey.withOpacity(0.2);
    
    if (_checked && !isPrefilled) {
      cellBg = isCorrect ? AppColors.successLight : AppColors.errorLight;
      borderCol = isCorrect ? AppColors.success : AppColors.error;
    }

    Widget inputWidget;

    if (isPrefilled) {
      inputWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.withOpacity(0.2), width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _controllers[index].text,
                style: GoogleFonts.nunito(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary.withOpacity(0.6),
                ),
              ),
            ),
            const Icon(Icons.lock_outline_rounded, size: 16, color: Colors.grey),
          ],
        ),
      );
    } else {
      inputWidget = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controllers[index],
            focusNode: _focusNodes[index],
            enabled: !_allCorrect,
            style: GoogleFonts.nunito(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: 'Type...',
              hintStyle: GoogleFonts.nunito(
                fontSize: 14,
                color: AppColors.textSecondary.withOpacity(0.4),
                fontWeight: FontWeight.w600,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              filled: true,
              fillColor: cellBg == Colors.transparent ? Colors.white : cellBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderCol, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderCol, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: accentColor, width: 2),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderCol, width: 1.5),
              ),
              suffixIcon: _checked
                  ? (isCorrect
                      ? const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20)
                      : const Icon(Icons.cancel_rounded, color: AppColors.error, size: 20))
                  : null,
            ),
          ),
          if (_checked && !isCorrect)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(
                'Antwoord: ${widget.verb.getConjugation(pronoun.key)}',
                style: GoogleFonts.nunito(
                  fontSize: 12,
                  color: AppColors.error,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      );
    }

    Widget rowWidget = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Pronoun Column
          Expanded(
            flex: 4,
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.nunito(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
                children: [
                  TextSpan(text: pronoun.spanish),
                  TextSpan(
                    text: '\n(${pronoun.dutch})',
                    style: GoogleFonts.nunito(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Input Column
          Expanded(
            flex: 6,
            child: inputWidget,
          ),
        ],
      ),
    );

    // If answer is incorrect and checked, add shake animation
    if (_checked && !isCorrect && !isPrefilled) {
      rowWidget = rowWidget
          .animate(key: ValueKey('row_shake_${index}_$_shakeKey'))
          .shake(hz: 5, duration: 400.ms, curve: Curves.easeInOut);
    }

    return rowWidget;
  }

  Widget _buildAccentBar() {
    if (_allCorrect) return const SizedBox.shrink();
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
    final String label = _allCorrect ? 'Voltooien' : 'Controleer';
    final Color buttonColor = _allCorrect ? AppColors.success : accentColor;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_checked && _allCorrect)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.success.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('🎉', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Text(
                    'Perfect gedaan! +50 XP verdiend!',
                    style: GoogleFonts.nunito(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF166534),
                    ),
                  ),
                ],
              ),
            ).animate().scale(curve: Curves.elasticOut, duration: 400.ms),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _allCorrect ? () => Navigator.pop(context) : _checkAnswers,
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
                elevation: 2,
                shadowColor: buttonColor.withOpacity(0.3),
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
        ],
      ),
    );
  }

  Future<void> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Oefening verlaten?', style: GoogleFonts.nunito(fontWeight: FontWeight.w800)),
        content: Text('Je voortgang in deze oefening gaat verloren.', style: GoogleFonts.nunito()),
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
