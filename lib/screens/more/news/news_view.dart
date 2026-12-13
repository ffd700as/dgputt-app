import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/screens/putt/components/admin_entrance.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class NewsView extends StatefulWidget {
  const NewsView({super.key});

  @override
  State<NewsView> createState() => _NewsViewState();
}

class _NewsViewState extends State<NewsView> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController contentController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  final String uid = FirebaseAuth.instance.currentUser!.uid;

  String? newsPostId = '';

  final DatabaseReference newsRef = FirebaseDatabase.instance.ref('_news');

  Future publishNewsPost({String? title, content}) async {
    newsPostId = newsRef.push().key;
    await newsRef.child(newsPostId!).set({
      'id': newsPostId,
      'title': title,
      'content': content,
      'likes': 0,
      'date': DateTime.now().toIso8601String(),
      'author': uid,
      'category': category,
    });
  }

  // Available filter categories
  final List<String> filters = [
    'all',
    'app features',
    'user stories',
    'tips & technique',
  ];

  final List<String> categories = [
    'app features',
    'user stories',
    'tips & technique',
  ];

  String category = '';
  String chosenFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final String uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        title: AppText.heading2('Blog'),
        actions: [
          AdminEntrance(
            icon: Icons.add,
            uid: uid,
            press: () => showCreateNewsForm(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter bar
          SizedBox(
            height: 56,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, __) => const HorizontalGap.small(),
              itemBuilder: (context, index) {
                final f = filters[index];
                final selected = chosenFilter == f;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: selected
                        ? context.appColors.secondary
                        : context.appColors.secondary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(32),
                    onTap: () => setState(() => chosenFilter = f),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.filter_alt
                                : Icons.filter_alt_outlined,
                            size: 16,
                            color: selected
                                ? context.appColors.surface
                                : context.appColors.textPrimary,
                          ),
                          const HorizontalGap.small(),
                          Text(
                            f.capitalizeFirst,
                            style: selected
                                ? context.appText.bodySmall.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: context.appColors.onSecondary,
                                  )
                                : context.appText.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: NewsFeed(
              filter: chosenFilter,
              onLongPressCallback: showEditNewsForm,
            ),
          ),
        ],
      ),
    );
  }

  showCreateNewsForm(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      height: 0.69,
      header: 'Create News Post',
      content: [
        StatefulBuilder(
          builder: (context, StateSetter setState) {
            return Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    keyboardType: TextInputType.text,
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'News Title*'),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a title';
                      }
                      return null;
                    },
                  ),
                  const VerticalGap.medium(),
                  TextFormField(
                    minLines: 5,
                    maxLines: 6,
                    keyboardType: TextInputType.multiline,
                    controller: contentController,
                    decoration: const InputDecoration(
                      labelText: 'News content*',
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter some content';
                      }
                      return null;
                    },
                  ),
                  const VerticalGap.medium(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: categories.map((c) {
                        final bool selected = category == c;
                        Color base = context.appColors.secondary;
                        return GestureDetector(
                          onTap: () => setState(() => category = c),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? base.withValues(alpha: 0.9)
                                  : base.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: selected
                                    ? base
                                    : base.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              c.capitalizeFirst,
                              style: selected
                                  ? context.appText.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: context.appColors.onSecondary,
                                    )
                                  : context.appText.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const VerticalGap.medium(),
                  AppButton.primary(
                    label: 'Publish Post',
                    onPressed: () async {
                      if (_formKey.currentState!.validate() &&
                          category.isNotEmpty) {
                        await publishNewsPost(
                          title: titleController.text,
                          content: contentController.text,
                        );
                        titleController.clear();
                        contentController.clear();
                        category = '';
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  void showEditNewsForm(BuildContext context, NewsTile newsTile) {
    titleController.text = newsTile.title!;
    contentController.text = newsTile.content!;
    category = newsTile.category!;

    bottomSheetScrollcontrolled(
      context: context,
      height: 0.69,
      header: 'Edit News Post',
      content: [
        StatefulBuilder(
          builder: (context, StateSetter setState) {
            return Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    keyboardType: TextInputType.text,
                    controller: titleController,
                    decoration: const InputDecoration(labelText: 'News Title*'),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a title';
                      }
                      return null;
                    },
                  ),
                  const VerticalGap.medium(),
                  TextFormField(
                    minLines: 5,
                    maxLines: 6,
                    keyboardType: TextInputType.multiline,
                    controller: contentController,
                    decoration: const InputDecoration(
                      labelText: 'News content*',
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter some content';
                      }
                      return null;
                    },
                  ),
                  const VerticalGap.medium(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: categories.map((c) {
                        final bool selected = category == c;
                        Color base = c == 'app features'
                            ? context.appColors.success
                            : c == 'user stories'
                            ? context.gameColors.shuffle
                            : context.gameColors.roundHighlight;
                        return GestureDetector(
                          onTap: () => setState(() => category = c),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? base.withValues(alpha: 0.9)
                                  : base.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: selected
                                    ? base
                                    : base.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              c.capitalizeFirst,
                              style: selected
                                  ? context.appText.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: context.appColors.onSecondary,
                                    )
                                  : context.appText.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const VerticalGap.medium(),
                  AppButton.primary(
                    label: 'Update Post',
                    onPressed: () async {
                      if (_formKey.currentState!.validate()) {
                        await newsRef.child(newsTile.id!).update({
                          'title': titleController.text,
                          'content': contentController.text,
                          'category': category,
                        });
                        titleController.clear();
                        contentController.clear();
                        category = '';
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                      }
                    },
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

class NewsFeed extends StatefulWidget {
  final String filter;
  final Function(BuildContext, NewsTile) onLongPressCallback;

  const NewsFeed({
    super.key,
    required this.filter,
    required this.onLongPressCallback,
  });

  @override
  State<NewsFeed> createState() => _NewsFeedState();
}

class _NewsFeedState extends State<NewsFeed> {
  @override
  Widget build(BuildContext context) {
    final DatabaseReference newsRef = FirebaseDatabase.instance.ref('_news');
    return RefreshIndicator.adaptive(
      onRefresh: () async => setState(() {}),
      child: StreamBuilder<DatabaseEvent>(
        stream: newsRef.onValue,
        builder: (context, AsyncSnapshot<DatabaseEvent> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoadingPlaceholders();
          }
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
            return ListView(
              children: [
                SizedBox(
                  height: 240,
                  child: Center(child: AppText.bodySmall('No posts yet')),
                ),
              ],
            );
          }
          Map raw = snapshot.data!.snapshot.value as Map;
          List allNews = [];
          raw.forEach((key, v) {
            allNews.add({'title': key, ...v});
          });
          allNews.sort((a, b) => b['date'].compareTo(a['date']));
          if (widget.filter != 'all') {
            allNews = allNews
                .where((n) => n['category'] == widget.filter)
                .toList();
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
            itemCount: allNews.length,
            separatorBuilder: (_, __) => const VerticalGap.small(),
            itemBuilder: (context, index) {
              final ai = allNews[index];
              return NewsTile(
                id: ai['id'],
                title: ai['title'],
                date: ai['date'],
                author: ai['author'],
                content: ai['content'],
                likes: ai['likes'],
                newsRef: newsRef.child(ai['id']),
                category: ai['category'],
                onLongPressCallback: widget.onLongPressCallback,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildLoadingPlaceholders() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
      itemCount: 4,
      itemBuilder: (context, i) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: ShimmerCardPlaceholder(),
      ),
    );
  }
}

class ShimmerCardPlaceholder extends StatefulWidget {
  const ShimmerCardPlaceholder({super.key});

  @override
  State<ShimmerCardPlaceholder> createState() => _ShimmerCardPlaceholderState();
}

class _ShimmerCardPlaceholderState extends State<ShimmerCardPlaceholder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double t = _controller.value;
        return Container(
          decoration: BoxDecoration(
            color: context.appColors.background,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: context.appColors.secondary.withValues(alpha: 0.08),
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _shimmerBar(width: 180 + 60 * (1 - t)),
              const VerticalGap.medium(),
              _shimmerBar(width: double.infinity),
              const VerticalGap.small(),
              _shimmerBar(width: double.infinity),
              const VerticalGap.small(),
              _shimmerBar(width: 140),
            ],
          ),
        );
      },
    );
  }

  Widget _shimmerBar({double? width}) {
    return FractionallySizedBox(
      widthFactor: width == double.infinity ? 1 : null,
      child: Container(
        width: width == double.infinity ? null : width,
        height: 12,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: LinearGradient(
            colors: [
              context.appColors.surface.withValues(alpha: 0.05),
              context.appColors.surface.withValues(alpha: 0.12),
              context.appColors.surface.withValues(alpha: 0.05),
            ],
            begin: const Alignment(-1, 0),
            end: const Alignment(1, 0),
            stops: const [0.05, 0.5, 0.95],
            transform: const GradientRotation(0),
          ),
        ),
      ),
    );
  }
}

class NewsTile extends StatelessWidget {
  final String? id;
  final String? title;
  final String? author;
  final String? content;
  final String? date;
  final int? likes;
  final String? category;
  final DatabaseReference newsRef;
  final Function(BuildContext, NewsTile) onLongPressCallback;
  const NewsTile({
    super.key,
    required this.title,
    required this.content,
    this.date,
    this.likes,
    this.id,
    this.author,
    required this.newsRef,
    this.category,
    required this.onLongPressCallback,
  });

  @override
  Widget build(BuildContext context) {
    ConvertServices convert = ConvertServices();
    final String uid = FirebaseAuth.instance.currentUser!.uid;
    DatabaseReference userRef = FirebaseDatabase.instance
        .ref('_users')
        .child(uid);
    final likedRef = userRef.child('likedNews').child(id!);
    final readRef = userRef.child('readNews').child(id!);

    Future<String> displayNameFuture = convert.getDisplayNameFromUid(author);
    return StreamBuilder<DatabaseEvent>(
      stream: likedRef.onValue,
      builder: (context, likedSnap) {
        final bool liked =
            likedSnap.hasData && likedSnap.data!.snapshot.value != null;
        return StreamBuilder<DatabaseEvent>(
          stream: readRef.onValue,
          builder: (context, readSnap) {
            final bool read =
                readSnap.hasData && readSnap.data!.snapshot.value != null;
            return _StyledNewsCard(
              id: id!,
              title: title!,
              content: content!,
              date: date!,
              authorFuture: displayNameFuture,
              liked: liked,
              read: read,
              category: category,
              newsRef: newsRef,
              onToggleLike: () async {
                // Optimistic: update server; like count update triggers only this card's count stream.
                final int currentLikes =
                    (await newsRef.child('likes').once()).snapshot.value as int;
                if (liked) {
                  await likedRef.remove();
                  if (currentLikes > 0) {
                    newsRef.update({'likes': currentLikes - 1});
                  }
                } else {
                  await likedRef.set(true);
                  newsRef.update({'likes': currentLikes + 1});
                }
              },
              onMarkRead: () => read ? null : readRef.set(true),
              onEdit: author == uid
                  ? () => onLongPressCallback(context, this)
                  : null,
            );
          },
        );
      },
    );
  }
}

class _StyledNewsCard extends StatefulWidget {
  final String id;
  final String title;
  final String content;
  final String date;
  final Future<String> authorFuture;
  final bool liked;
  final bool read;
  final String? category;
  final DatabaseReference newsRef;
  final VoidCallback onToggleLike;
  final VoidCallback onMarkRead;
  final VoidCallback? onEdit;
  const _StyledNewsCard({
    required this.id,
    required this.title,
    required this.content,
    required this.date,
    required this.authorFuture,
    required this.liked,
    required this.read,
    required this.category,
    required this.newsRef,
    required this.onToggleLike,
    required this.onMarkRead,
    this.onEdit,
  });

  @override
  State<_StyledNewsCard> createState() => _StyledNewsCardState();
}

class _StyledNewsCardState extends State<_StyledNewsCard> {
  bool _expanded = false;

  Color _categoryColor(String? c) {
    if (c == 'app features') return context.appColors.success;
    if (c == 'user stories') return context.gameColors.shuffle;
    if (c == 'tips & technique') return context.gameColors.roundHighlight;
    return context.appColors.secondary;
  }

  @override
  Widget build(BuildContext context) {
    // Category color only used for the category badge now.
    final color = _categoryColor(widget.category);
    return GestureDetector(
      onLongPress: widget.onEdit,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.all(0),
        decoration: BoxDecoration(
          color: context.appColors.background,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: context.appColors.secondary.withValues(alpha: 0.15),
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                setState(() => _expanded = !_expanded);
                if (_expanded) widget.onMarkRead();
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                widget.title,
                                style: context.appText.body
                                    .copyWith(fontWeight: FontWeight.bold)
                                    .copyWith(fontSize: 18),
                              ),
                            ),
                            if (!widget.read)
                              Container(
                                height: 12,
                                width: 12,
                                decoration: BoxDecoration(
                                  color: context.appColors.error,
                                  borderRadius: BorderRadius.circular(32),
                                ),
                              ),
                          ],
                        ),
                        const VerticalGap.small(),
                        Row(
                          children: [
                            _CategoryChip(
                              color: color,
                              label:
                                  widget.category?.capitalizeFirst ?? 'General',
                            ),
                            const HorizontalGap.small(),
                            Icon(
                              Icons.calendar_month,
                              size: 14,
                              color: context.appColors.textPrimary.withValues(
                                alpha: 0.55,
                              ),
                            ),
                            const HorizontalGap.tiny(),
                            AppText.label(
                              DateFormat(
                                'dd.MMM y • HH:mm',
                              ).format(DateTime.parse(widget.date)),
                            ),
                            const HorizontalGap.small(),
                            FutureBuilder(
                              future: widget.authorFuture,
                              builder: (context, snap) {
                                if (!snap.hasData) {
                                  return AppText.label('…');
                                }
                                return AppText.label('• ${snap.data}');
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  AnimatedCrossFade(
                    firstChild: Container(),
                    secondChild: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: AppText.body(widget.content),
                    ),
                    crossFadeState: _expanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 220),
                  ),
                  // Actions bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                    child: Row(
                      children: [
                        _AnimatedLikeButton(
                          liked: widget.liked,
                          onTap: widget.onToggleLike,
                        ),
                        const HorizontalGap.tiny(),
                        LikesCounter(newsRef: widget.newsRef),
                        const Spacer(),
                        IconButton(
                          splashRadius: 20,
                          icon: Icon(
                            _expanded ? Icons.expand_less : Icons.expand_more,
                          ),
                          onPressed: () {
                            setState(() => _expanded = !_expanded);
                            if (_expanded) widget.onMarkRead();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final Color color;
  final String label;
  const _CategoryChip({required this.color, required this.label});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 1),
      ),
      child: Text(label, style: context.appText.label.copyWith(color: color)),
    );
  }
}

class _AnimatedLikeButton extends StatefulWidget {
  final bool liked;
  final VoidCallback onTap;
  const _AnimatedLikeButton({required this.liked, required this.onTap});
  @override
  State<_AnimatedLikeButton> createState() => _AnimatedLikeButtonState();
}

class _AnimatedLikeButtonState extends State<_AnimatedLikeButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
    if (widget.liked) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.liked != widget.liked) {
      if (widget.liked) {
        _controller.forward(from: 0.0);
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color accent = context.appColors.secondary;
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final scale =
              0.9 + 0.1 * Curves.easeOutBack.transform(_controller.value);
          final fillAlpha =
              0.25 + 0.6 * _controller.value; // from subtle to more solid
          return Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: fillAlpha),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: accent.withValues(
                    alpha: 0.5 + 0.5 * _controller.value,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.thumb_up_alt_outlined,
                        size: 18,
                        color: accent.withValues(
                          alpha: 0.9 - 0.6 * _controller.value,
                        ),
                      ),
                      Opacity(
                        opacity: _controller.value,
                        child: Icon(
                          Icons.thumb_up,
                          size: 18,
                          color: context.appColors.surfaceMutedStrong,
                        ),
                      ),
                    ],
                  ),
                  const HorizontalGap.tiny(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(scale: anim, child: child),
                    ),
                    child: Text(
                      widget.liked ? 'Liked' : 'Like',
                      key: ValueKey(widget.liked),
                      style: widget.liked
                          ? context.appText.bodySmall.copyWith(
                              fontWeight: FontWeight.bold,
                              color: context.appColors.onSecondary,
                            )
                          : context.appText.bodySmall
                                .copyWith(fontWeight: FontWeight.bold)
                                .copyWith(color: accent),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class LikesCounter extends StatelessWidget {
  final DatabaseReference newsRef;

  const LikesCounter({super.key, required this.newsRef});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DatabaseEvent>(
      stream: newsRef.onValue,
      builder: (BuildContext context, AsyncSnapshot<DatabaseEvent> snapshot) {
        if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
          return const SizedBox.shrink();
        }
        final data = snapshot.data!.snapshot.value as Map;
        final int likes = data['likes'] as int? ?? 0;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, anim) =>
              ScaleTransition(scale: anim, child: child),
          child: Text(
            likes.toString(),
            key: ValueKey(likes),
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(
                  color: context.appColors.textPrimary.withValues(alpha: 0.85),
                ),
          ),
        );
      },
    );
  }
}
