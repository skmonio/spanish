class SubjectPronoun {
  final String key; // 'yo', 'tú', 'él', 'nosotros', 'vosotros', 'ellos'
  final String spanish; // e.g., 'yo', 'tú', 'él, ella, usted'
  final String dutch; // e.g., 'ik', 'jij', 'hij, zij, u'

  const SubjectPronoun({
    required this.key,
    required this.spanish,
    required this.dutch,
  });
}

class Verb {
  final String id;
  final String infinitive;
  final String translationDutch;
  final String type; // e.g. 'Regulier -ar', 'Regulier -er', 'Regulier -ir', 'Reflexief', 'Irregulier'
  final Map<String, String> conjugations; // e.g. {'yo': 'hablo', 'tú': 'hablas', ...}
  final String emoji;

  const Verb({
    required this.id,
    required this.infinitive,
    required this.translationDutch,
    required this.type,
    required this.conjugations,
    required this.emoji,
  });

  String getConjugation(String pronounKey) => conjugations[pronounKey] ?? '';
}

class ConjugationSentence {
  final String id;
  final String sentenceBefore; // Text before the blank
  final String sentenceAfter;  // Text after the blank
  final String verbInfinitive; // Infinitive verb to conjugate
  final String correctConjugation; // The correct answer
  final String pronounKey; // Subject pronoun key
  final String translationDutch; // Dutch translation of the sentence for context/hint

  const ConjugationSentence({
    required this.id,
    required this.sentenceBefore,
    required this.sentenceAfter,
    required this.verbInfinitive,
    required this.correctConjugation,
    required this.pronounKey,
    required this.translationDutch,
  });
}

const List<SubjectPronoun> subjectPronouns = [
  SubjectPronoun(key: 'yo', spanish: 'yo', dutch: 'ik'),
  SubjectPronoun(key: 'tú', spanish: 'tú', dutch: 'jij'),
  SubjectPronoun(key: 'él', spanish: 'él, ella, usted', dutch: 'hij, zij, u'),
  SubjectPronoun(key: 'nosotros', spanish: 'nosotros, nosotras', dutch: 'wij'),
  SubjectPronoun(key: 'vosotros', spanish: 'vosotros, vosotras', dutch: 'jullie'),
  SubjectPronoun(key: 'ellos', spanish: 'ellos, ellas, ustedes', dutch: 'zij, u'),
];
