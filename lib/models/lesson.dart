import 'dart:math';
import 'package:flutter/material.dart';

class Flashcard {
  final String id;
  final String spanish;
  final List<String> dutchAnswers;
  final String? hint;

  const Flashcard({
    required this.id,
    required this.spanish,
    required this.dutchAnswers,
    this.hint,
  });

  String get primaryAnswer => dutchAnswers.first;

  bool checkAnswer(String userAnswer) {
    final user = _normalize(userAnswer);
    if (user.isEmpty) return false;
    return dutchAnswers.any((a) => _normalize(a) == user);
  }

  String _normalize(String s) {
    return s
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'^[.…\s]+'), '')
        .replaceAll(RegExp(r'[!?.,;:¡¿]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class Lesson {
  final String id;
  final String titleDutch;
  final String titleSpanish;
  final String emoji;
  final Color color;
  final List<Flashcard> cards;

  const Lesson({
    required this.id,
    required this.titleDutch,
    required this.titleSpanish,
    required this.emoji,
    required this.color,
    required this.cards,
  });
}

class CardResult {
  final Flashcard card;
  final bool wasCorrect;
  final String userAnswer;

  CardResult({
    required this.card,
    required this.wasCorrect,
    required this.userAnswer,
  });
}

class ExerciseSession {
  final Lesson lesson;
  final List<Flashcard> cards;
  int currentIndex;
  int score;
  int streak;
  int maxStreak;
  final List<CardResult> results;

  ExerciseSession({
    required this.lesson,
    required List<Flashcard> sourceCards,
  })  : cards = List.of(sourceCards)..shuffle(Random()),
        currentIndex = 0,
        score = 0,
        streak = 0,
        maxStreak = 0,
        results = [];

  bool get isComplete => currentIndex >= cards.length;
  bool get isOutOfLives => false;
  Flashcard get currentCard => cards[currentIndex];
  double get progress => cards.isEmpty ? 0 : currentIndex / cards.length;
  int get totalCards => cards.length;
  int get correctCount => results.where((r) => r.wasCorrect).length;
  int get stars {
    if (totalCards == 0) return 0;
    final ratio = correctCount / totalCards;
    if (ratio >= 0.9) return 3;
    if (ratio >= 0.6) return 2;
    if (ratio > 0) return 1;
    return 0;
  }

  void recordResult({required bool correct, required String userAnswer}) {
    results.add(CardResult(
      card: currentCard,
      wasCorrect: correct,
      userAnswer: userAnswer,
    ));
    if (correct) {
      score += 10;
      streak++;
      if (streak > maxStreak) maxStreak = streak;
    } else {
      streak = 0;
    }
    currentIndex++;
  }
}
