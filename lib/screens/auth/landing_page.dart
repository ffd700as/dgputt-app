import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/user_flow_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  int currentPage = 0;

  List<Map<String, String>> titleAndText = [
    {
      'title': 'Practice with intent',
      'text':
          'Build repeatable routines that mirror real pressure. Every putt you log keeps your sessions focused and measurable.',
    },
    {
      'title': 'See progress instantly',
      'text':
          'Scorecards, streaks, and historical trends surface your strongest ranges and the ones that need love-no spreadsheets required.',
    },
    {
      'title': 'Step up with confidence',
      'text':
          'Arrive at the course knowing you’ve already put in the reps. dgputt keeps you accountable so every putt feels makeable.',
    },
  ];
  @override
  Widget build(BuildContext context) {
    var userFlowProvider = Provider.of<UserFlowProvider>(context);
    return Scaffold(
      backgroundColor: context.appColors.background,
      body: SafeArea(
        child: Padding(
          padding: context.appDimensions.paddingPage,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (currentPage < 2)
                    AppButton.text(
                      label: 'Skip',
                      onPressed: userFlowProvider.changeLandingStatus,
                    ),
                ],
              ),
              const Spacer(),
              Flexible(
                flex: 10,
                child: PageView.builder(
                  onPageChanged: (value) {
                    setState(() {
                      currentPage = value;
                    });
                  },
                  itemCount: titleAndText.length,
                  itemBuilder: (context, index) {
                    return LandingContent(
                      titleAndText: titleAndText,
                      index: index,
                    );
                  },
                ),
              ),
              Flexible(
                flex: 1,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    titleAndText.length,
                    (index) => buildDot(index: index),
                  ),
                ),
              ),
              const Spacer(),
              Flexible(
                child: currentPage < 2
                    ? const SizedBox(height: 50)
                    : AppButton.primary(
                        label: 'Get Started',
                        onPressed: userFlowProvider.changeLandingStatus,
                      ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  AnimatedContainer buildDot({int? index}) {
    return AnimatedContainer(
      duration: context.appSpacing.animationDuration,
      margin: EdgeInsets.symmetric(horizontal: context.appSpacing.verticalXs),
      height: 8,
      width: currentPage == index ? 20 : 8,
      decoration: BoxDecoration(
        color: currentPage == index
            ? context.appColors.secondary
            : context.appColors.surfaceMutedStrong,
        borderRadius: BorderRadius.circular(
          context.appDimensions.radiusCard / 2,
        ),
      ),
    );
  }
}

class LandingContent extends StatelessWidget {
  final List<Map<String, String>>? titleAndText;
  final int? index;

  const LandingContent({super.key, this.titleAndText, this.index});

  @override
  Widget build(BuildContext context) {
    final entry = titleAndText![index!];
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(
        horizontal: context.appSpacing.verticalSm,
        vertical: context.appSpacing.verticalSm,
      ),
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        boxShadow: [
          BoxShadow(
            color: context.appColors.surfaceMuted.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.label('0${index! + 1}', color: context.appColors.textMuted),
          const VerticalGap.small(),
          AppText.heading2(entry['title']!),
          const VerticalGap.small(),
          AppText.body(entry['text']!),
        ],
      ),
    );
  }
}
