import 'dart:async';

import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/tag_sheet.dart';
import 'package:dgputt/components/subscribe_button.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/providers/tag_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class TagSettings extends StatefulWidget {
  const TagSettings({super.key});

  @override
  State<TagSettings> createState() => _TagSettingsState();
}

class _TagSettingsState extends State<TagSettings> {
  List<String> chosenTags = [];

  void _updateTags(List<String>? tags) {
    setState(() {
      chosenTags = tags!;
    });
  }

  Map<String, bool> tagCheckStates = {};
  List<dynamic> userCreatedTagsItems = [];

  bool free = false;

  @override
  void initState() {
    super.initState();
    _fetchTagsFromDatabase();
    final TagProvider tagProvider = Provider.of<TagProvider>(
      context,
      listen: false,
    );
    for (var tag in tagProvider.selectedTags) {
      tagCheckStates[tag.title] = tagProvider.selectedTags.contains(tag);
    }
    categories = tagProvider.tagCategories;

    Provider.of<RevenueCatProvider>(
      context,
      listen: false,
    ).updatePurchaserStatus();
    // print('tagCheckStates: $tagCheckStates');
  }

  final TextEditingController _tagTitleController = TextEditingController();
  String? _selectedCategory;
  late List<String> categories;

  StreamSubscription? _userTagsSubscription;

  Future<void> _fetchTagsFromDatabase() async {
    final userTagsRef = FirebaseDatabase.instance
        .ref('_users')
        .child(FirebaseAuth.instance.currentUser!.uid)
        .child('tags');

    _userTagsSubscription = userTagsRef.onValue.listen((event) {
      Map<String, List<Tag>> categoryToTags = {};
      Map<dynamic, dynamic>? tags =
          event.snapshot.value as Map<dynamic, dynamic>?;

      if (tags != null) {
        tags.forEach((key, values) {
          Tag tag = Tag(values["title"], values["category"]);
          categoryToTags.putIfAbsent(tag.category, () => []).add(tag);
        });

        // Convert the map to a flat list similar to the 'items' list
        List<dynamic> userCreatedItems = [];
        categoryToTags.forEach((category, tags) {
          userCreatedItems.add(category);
          userCreatedItems.addAll(tags);
        });

        if (mounted) {
          // Check if the widget is still in the tree.
          setState(() {
            userCreatedTagsItems = userCreatedItems;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
    _userTagsSubscription
        ?.cancel(); // Cancel the subscription when the widget is disposed.
  }

  void _addTagToDatabase() {
    if (_tagTitleController.text.isNotEmpty && _selectedCategory != null) {
      final newTag = Tag(
        _tagTitleController.text.toLowerCase(),
        _selectedCategory!,
      );

      final userTagsRef = FirebaseDatabase.instance
          .ref('_users')
          .child(FirebaseAuth.instance.currentUser!.uid)
          .child('tags');

      userTagsRef
          .child(newTag.title)
          .set({'title': newTag.title, 'category': newTag.category})
          .then((_) {
            if (!mounted) return;
            showSuccessSnackbar(
              'Tag Created',
              '${_tagTitleController.text} is created and saved!',
              context,
            );
            setState(() {
              _tagTitleController.clear();
              _selectedCategory = null;
            });
          })
          .catchError((error) {
            if (kDebugMode) {
              print(error);
            }
          });
    } else {
      showErrorSnackbar(
        'Missing fields',
        'Please fill out all fields!',
        context,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tagProvider = Provider.of<TagProvider>(context);
    final entitlement = Provider.of<RevenueCatProvider>(context).entitlement;
    final groupedTags = tagProvider.getGroupedAndSortedTags();
    final items = groupedTags.entries.expand((entry) {
      return [entry.key, ...entry.value];
    }).toList();

    if (entitlement == Entitlement.free) {
      free = true;
    }

    if (kDebugMode) {
      print(free);
    }
    return Scaffold(
      appBar: AppBar(
        title: AppText.heading1('Tags', context: context),
        actions: [
          IconButton(
            onPressed: showAboutTagsSheet,
            icon: const Icon(Icons.info_outline),
          ),
          TagSheet(update: _updateTags),
        ],
      ),
      body: ListView(
        children: [
          /*     ElevatedButton(
            onPressed: settingsProvider.restoreDefaultTags,
            child: AppText.body(
              "Restore Default Tags",
              fontWeight: FontWeight.bold,
            ),
          ), */
          Card(
            child: ExpansionTile(
              title: AppText.body('dgputt Tags', fontWeight: FontWeight.bold),
              subtitle: AppText.bodySmall('Select which tags to use'),
              trailing: Icon(
                Icons.expand_more,
                color: context.appColors.textPrimary,
              ),
              backgroundColor: context.appColors.background,
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.5,
                  child: ListView.builder(
                    itemCount: items.length,
                    shrinkWrap: true,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      if (item is String) {
                        // It's a category name.
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0, left: 16.0),
                          child: AppText.bodySmall(
                            item.toUpperCase(),
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      } else if (item is Tag) {
                        // It's a tag.
                        return Card(
                          elevation: 0,
                          child: CheckboxListTile(
                            title: AppText.bodySmall(item.title),
                            value: tagCheckStates[item.title] ?? false,
                            onChanged: (bool? value) {
                              setState(() {
                                tagCheckStates[item.title] = value!;
                              });
                              if (value!) {
                                tagProvider.addTag(item);
                              } else {
                                tagProvider.removeTag(item);
                              }
                            },
                          ),
                        );
                      } else {
                        return const SizedBox.shrink();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          Card(
            child: ExpansionTile(
              collapsedBackgroundColor: free ? Colors.grey : null,
              backgroundColor: free
                  ? Colors.grey.withValues(alpha: 0.3)
                  : context.appColors.background,
              title: AppText.body('Your Tags', fontWeight: FontWeight.bold),
              subtitle: AppText.bodySmall('Create your own tags'),
              trailing: Icon(
                free ? Icons.lock : Icons.expand_more,
                color: context.appColors.textPrimary,
              ),
              children: free
                  ? [
                      AppText.body(
                        'You need a subscription to create your own Tags.',
                        context: context,
                      ),
                      const VerticalGap.small(),
                      const SubscribeButton(),
                    ]
                  : [
                      AppButton.primary(
                        label: 'Create Tag',
                        onPressed: (showAddTagSheet) as void Function()?,
                        icon: Icons.add,
                        isLoading: false,
                      ),
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.5,
                        child: ListView.builder(
                          itemCount: userCreatedTagsItems.length,
                          itemBuilder: (context, index) {
                            // print('userCreatedTagsItems: $userCreatedTagsItems');
                            final userCreatedItem = userCreatedTagsItems[index];
                            if (userCreatedItem is String) {
                              // It's a category name.
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: 8.0,
                                  left: 16.0,
                                ),
                                child: AppText.bodySmall(
                                  userCreatedItem.toUpperCase(),
                                  fontWeight: FontWeight.bold,
                                ),
                              );
                            } else if (userCreatedItem is Tag) {
                              //  print('Tag: ${userCreatedItem.title}');
                              // It's a tag.
                              final tag = userCreatedItem;
                              //  print('Tag after casting: ${tag.title}');
                              return Card(
                                elevation: 0,
                                child: CheckboxListTile(
                                  title: AppText.bodySmall(
                                    tag.title.capitalize,
                                  ),
                                  value: tagCheckStates[tag.title] ?? false,
                                  onChanged: (bool? value) {
                                    setState(() {
                                      tagCheckStates[tag.title] = value!;
                                    });
                                    //  print('tagCheckStates: $tagCheckStates');
                                    if (value!) {
                                      tagProvider.addTag(tag);
                                    } else {
                                      tagProvider.removeTag(tag);
                                    }
                                  },
                                ),
                              );
                            } else {
                              return const SizedBox.shrink();
                            }
                          },
                        ),
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }

  showAboutTagsSheet() {
    return bottomSheetScrollcontrolled(
      context: context,
      header: 'About Tags',
      height: 0.9,
      content: [
        const Padding(
          padding: EdgeInsets.all(8.0),
          child: Column(
            children: [
              Text(
                "Tags are short, descriptive labels that you can attach to your putting rounds. Whether it's the weather conditions like 'headwind' or a new technique you're trying out like 'straddle', tags are a versatile way to categorize your practice sessions.\n"
                "\n"
                "Adding tags is as simple as tapping the Tag icon in the upper-right corner during a round. You can add one or multiple tags to better describe each session.\n"
                "\n"
                "dgputt comes preloaded with a set of commonly used tags. You can choose which tags are displayed. By tapping on a tag icon, you can also preview how it will look during a round.\n"
                "\n"
                "Later, in the 'Progress' section, you can filter and compare your stats based on these tags. This helps you gain insights into your performance under various conditions or techniques.\n"
                "\n"
                "Use tags to get the most out of your dgputt experience and become a better putter!",
              ),
            ],
          ),
        ),
      ],
    );
  }

  showAddTagSheet() {
    return bottomSheetScrollcontrolled(
      context: context,
      header: 'Create Tag',
      height: 0.4,
      content: [
        StatefulBuilder(
          builder: (context, StateSetter setState) {
            return Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                children: [
                  TextField(
                    controller: _tagTitleController,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(
                      labelText: 'New Tag Title',
                    ),
                    maxLength: 10,
                  ),
                  const VerticalGap.tiny(),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.appColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: context.appColors.textMuted,
                        width: 0.5,
                      ),
                    ),
                    child: DropdownButton<String>(
                      underline: Container(),
                      value: _selectedCategory,
                      style: context.appText.bodySmall,
                      iconEnabledColor: context.appColors.textPrimary,
                      padding: const EdgeInsets.only(left: 30),
                      items: categories.map((String category) {
                        return DropdownMenuItem<String>(
                          value: category,
                          child: Text(category.capitalize),
                        );
                      }).toList(),
                      onChanged: (newValue) {
                        setState(() {
                          _selectedCategory = newValue;
                        });
                      },
                      hint: AppText.body("New Tag Category", context: context),
                    ),
                  ),
                  const VerticalGap.medium(),
                  AppButton.primary(
                    label: 'Create Tag',
                    onPressed:
                        (() {
                              _addTagToDatabase();
                              setState(() {});
                            })
                            as void Function()?,
                    icon: Icons.save,
                    isLoading: false,
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
