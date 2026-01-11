// Classe pour représenter un challenge
class Challenge
{
  final String firstWord;   // "un" ou "une"
  final String secondWord;  // le premier mot saisi
  final String thirdWord;   // "sur" ou "dans"
  final String fourthWord;  // "un" ou "une"
  final String fifthWord;   // le deuxième mot saisi
  final List<String> forbiddenWords;

  Challenge({
    required this.firstWord,
    required this.secondWord,
    required this.thirdWord,
    required this.fourthWord,
    required this.fifthWord,
    required this.forbiddenWords,
  });

  // Pour transformer en JSON pour l'API
  Map<String, dynamic> toJson() {
    return {
      'first_word': firstWord,
      'second_word': secondWord,
      'third_word': thirdWord,
      'fourth_word': fourthWord,
      'fifth_word': fifthWord,
      'forbidden_words': forbiddenWords,
    };
  }

  // Pour reconstruire depuis un JSON
  factory Challenge.fromJson(Map<String, dynamic> json) {
    return Challenge(
      firstWord: json['first_word'] ?? "",
      secondWord: json['second_word'] ?? "",
      thirdWord: json['third_word'] ?? "",
      fourthWord: json['fourth_word'] ?? "",
      fifthWord: json['fifth_word'] ?? "",
      forbiddenWords: List<String>.from(json['forbidden_words'] ?? []),
    );
  }
}