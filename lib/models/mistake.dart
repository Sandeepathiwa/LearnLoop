class Mistake {
  const Mistake(
    this.id,
    this.prompt,
    this.correction,
    this.subject,
    this.reviews,
    this.due,
  );

  final String id;
  final String prompt;
  final String correction;
  final String subject;
  final int reviews;
  final DateTime due;

  Mistake.fromJson(Map<String, dynamic> json)
    : this(
        json['id'] as String,
        json['prompt'] as String,
        json['correction'] as String,
        json['subject'] as String,
        json['reviews'] as int,
        DateTime.parse(json['due'] as String),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'prompt': prompt,
    'correction': correction,
    'subject': subject,
    'reviews': reviews,
    'due': due.toUtc().toIso8601String(),
  };
}
