import 'dart:convert';

import 'package:dgputt/components/games/tag_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TagProvider with ChangeNotifier {
  static final List<String> _tagCategories = [
    'location',
    'basket',
    'condition',
    'elevation',
    'stance',
    'style',
    'putter',
    'other',
  ];

  static List<Tag> defaultTags = [
    const Tag('Indoor', 'loaction'),
    const Tag('Outdoor', 'loaction'),
    const Tag('Marksman', 'basket'),
    const Tag('ChampCap', 'basket'),
    const Tag('Elevated', 'basket'),
    const Tag('Headwind', 'condition'),
    const Tag('Tailwind', 'condition'),
    const Tag('Wet', 'condition'),
    const Tag('Cold', 'condition'),
    const Tag('Warm', 'condition'),
    const Tag('Uphill', 'elevation'),
    const Tag('Downhill', 'elevation'),
    const Tag('Straddle', 'stance'),
    const Tag('Stagger', 'stance'),
    const Tag('Knee', 'stance'),
    const Tag('Step', 'stance'),
    const Tag('Jump', 'stance'),
    const Tag('Spin', 'style'),
    const Tag('Push', 'style'),
    const Tag('Scuba', 'style'),
    const Tag('Turbo', 'style'),
  ];

  List<Tag> _tags = List.from(defaultTags);

  List<Tag> _selectedTags = List.from(defaultTags);

  TagProvider() {
    loadTags();
  }

  // Getters
  List<Tag> get tags => _tags;
  List<Tag> get selectedTags => _selectedTags;
  List<String> get tagCategories => _tagCategories;

  // Setters

  void setTags(List<Tag> newTags) {
    _tags = newTags;
    notifyListeners();
    saveTags();
  }

  void saveTags() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> stringTags = _selectedTags.map((tag) {
      return json.encode({'title': tag.title, 'category': tag.category});
    }).toList();

    prefs.setStringList('selectedTags', stringTags);
  }

  void loadTags() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? stringTags = prefs.getStringList('selectedTags');

    if (stringTags != null && stringTags.isNotEmpty) {
      _selectedTags = stringTags.map((jsonString) {
        Map<String, dynamic> jsonMap = json.decode(jsonString);
        String title = jsonMap['title'];
        String category = jsonMap['category'];

        return Tag(title, category);
      }).toList();
    }

    notifyListeners(); // Inform the listeners about the change
  }

  void addTag(Tag tag) {
    _selectedTags.add(tag);
    notifyListeners();
    saveTags();
  }

  void removeTag(Tag tag) {
    _selectedTags.removeWhere((t) => t.title == tag.title);
    notifyListeners();
    saveTags();
  }

  Map<String, List<Tag>> getGroupedAndSortedTags() {
    // Sort tags by title first.
    _tags.sort((a, b) => a.title.compareTo(b.title));

    // Group tags by category.
    var map = _tags.fold<Map<String, List<Tag>>>({}, (map, tag) {
      map[tag.category] = (map[tag.category] ?? [])..add(tag);
      return map;
    });

    // Sort the categories alphabetically and return a new sorted map.
    var sortedMap = Map.fromEntries(
      map.entries.toList()..sort((e1, e2) => e1.key.compareTo(e2.key)),
    );
    return sortedMap;
  }

  Future<void> restoreDefaultTags() async {
    // Set the _tags back to the default tags
    _selectedTags = List.from(defaultTags);

    final prefs = await SharedPreferences.getInstance();

    // Clear the saved tags in SharedPreferences
    await prefs.remove('selectedTags');

    notifyListeners();
  }
}
