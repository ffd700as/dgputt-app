class Routine {
  String title;
  String routine;

  Routine({required this.title, required this.routine});

  factory Routine.fromJson(Map<String, dynamic> json) {
    return Routine(title: json['title'], routine: json['routine']);
  }

  Map<String, dynamic> toJson() {
    return {'title': title, 'routine': routine};
  }
}
