const plateLabels = <String, String>{
  'proteinFood': 'Protein-rich food',
  'rawProduce': 'Raw vegetables / fruit',
  'carbFood': 'Carbohydrate-rich food',
  'cookedVegetables': 'Cooked vegetables',
  'curd': 'Curd / buttermilk',
};
const defaultPlate = <String, int>{
  'proteinFood': 100,
  'rawProduce': 200,
  'carbFood': 200,
  'cookedVegetables': 100,
  'curd': 100
};
const nutrientUnits = <String, String>{
  'Fiber': 'g',
  'Calcium': 'mg',
  'Iron': 'mg',
  'Magnesium': 'mg',
  'Zinc': 'mg',
  'Vitamin C': 'mg',
  'Vitamin D': 'mcg',
  'Vitamin B12': 'mcg'
};

class PlateEntry {
  const PlateEntry({required this.id, required this.time, required this.grams});
  final String id;
  final String time;
  final Map<String, int> grams;
  int get totalGrams => grams.values.fold(0, (a, b) => a + b);
  Map<String, dynamic> toJson() => {'id': id, 'time': time, 'grams': grams};
  factory PlateEntry.fromJson(Map<String, dynamic> json) => PlateEntry(
      id: json['id'] as String,
      time: json['time'] as String,
      grams: (json['grams'] as Map)
          .map((k, v) => MapEntry(k as String, (v as num).toInt())));
}

class FoundationDay {
  FoundationDay({required this.date});
  final String date;
  int? steps;
  String stepsSource = '';
  String? stepsUpdated;
  final List<PlateEntry> plates = [];
  final Map<String, double> nutrients = {};
  bool sleepStagesLogged = false;
  Map<String, dynamic> toJson() => {
        'date': date,
        'steps': steps,
        'stepsSource': stepsSource,
        'stepsUpdated': stepsUpdated,
        'plates': plates.map((p) => p.toJson()).toList(),
        'nutrients': nutrients,
        'sleepStagesLogged': sleepStagesLogged
      };
  factory FoundationDay.fromJson(Map<String, dynamic> json) {
    final day = FoundationDay(date: json['date'] as String);
    day.steps = (json['steps'] as num?)?.toInt();
    day.stepsSource = json['stepsSource'] as String? ?? '';
    day.stepsUpdated = json['stepsUpdated'] as String?;
    day.sleepStagesLogged = json['sleepStagesLogged'] == true;
    day.plates.addAll((json['plates'] as List? ?? [])
        .map((p) => PlateEntry.fromJson(Map<String, dynamic>.from(p))));
    day.nutrients.addAll((json['nutrients'] as Map? ?? {})
        .map((k, v) => MapEntry(k as String, (v as num).toDouble())));
    return day;
  }
}
