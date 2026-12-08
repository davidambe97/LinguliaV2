class Phrase {
  final String phrase;

  Phrase({required this.phrase});

  factory Phrase.fromJson(Map<String, dynamic> json) {
    return Phrase(phrase: json['phrase']);
  }

  Map<String, dynamic> toJson() {
    return {'phrase': phrase};
  }
}
