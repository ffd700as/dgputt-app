import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/providers/tag_provider.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class TagSheet extends StatefulWidget {
  final ValueChanged<List<String>?>? update;

  const TagSheet({super.key, this.update});

  @override
  TagSheetState createState() => TagSheetState();
}

class TagSheetState extends State<TagSheet> {
  List<String>? _chosenTags;

  @override
  void initState() {
    super.initState();
    _chosenTags = <String>[];
    Provider.of<TagProvider>(context, listen: false).loadTags();
  }

  Map<String, List<Tag>> groupTagsByCategory(List<Tag> tags) {
    return tags.fold<Map<String, List<Tag>>>({}, (map, tag) {
      map[tag.category] = (map[tag.category] ?? [])..add(tag);
      return map;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: Stack(
        children: [
          IconButton(
            tooltip: 'Add tags',
            onPressed: () {
              bottomSheetScrollcontrolled(
                context: context,
                height: 0.69,
                header: 'Tags',
                content: [
                  AppText.body(
                    'Select tags for this round',
                    fontWeight: FontWeight.bold,
                  ),
                  Wrap(children: tagChips.toList()),
                ],
              );
            },
            icon: const Icon(Icons.local_offer),
          ),
          Positioned(
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(1),
              height: 20,
              width: 20,
              decoration: (BoxDecoration(
                color: context.appColors.error,
                borderRadius: BorderRadius.circular(10),
              )),
              child: FittedBox(
                child: AppText.bodySmall(
                  _chosenTags!.length.toString(),
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Iterable<Widget> get tagChips {
    List<Tag> tags = Provider.of<TagProvider>(
      context,
      listen: false,
    ).selectedTags;
    final groupedTags = groupTagsByCategory(tags);

    // Sorting the categories alphabetically
    final sortedCategories = groupedTags.keys.toList()..sort();

    return sortedCategories.map((category) {
      return Wrap(
        direction: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 20.0, bottom: 20.0),
            child: AppText.bodySmall(
              category.capitalize,
              fontWeight: FontWeight.bold,
            ),
          ),
          ...groupedTags[category]!.map(
            (tag) => StatefulBuilder(
              builder: (BuildContext context, StateSetter stateSetter) {
                return Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: FilterChip(
                    label: AppText.bodySmall(tag.title.capitalize),
                    selected: _chosenTags!.contains(tag.title),
                    onSelected: (bool selected) {
                      stateSetter(() {
                        if (selected) {
                          _chosenTags = List.from(_chosenTags!)..add(tag.title);
                        } else {
                          _chosenTags!.removeWhere((String title) {
                            return title == tag.title;
                          });
                        }
                      });
                      widget.update!(_chosenTags);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
    }).toList();
  }
}

class Tag {
  final String title;
  final String category;
  const Tag(this.title, this.category);
}
