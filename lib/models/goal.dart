class Goal {
  final int goal; // sluttverdi for målet

  Goal({required this.goal});

  // Gjør om til JSON
  Map<String, dynamic> toJson() => {'goal': goal};

  // Konverterer fra JSON
  factory Goal.fromJson(Map json, String id) {
    return Goal(goal: json['goal']);
  }
}
