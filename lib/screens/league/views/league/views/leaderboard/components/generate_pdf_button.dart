import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/leaderboard_pdf_service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class GeneratePdfButton extends StatefulWidget {
  final List<Map<String, dynamic>> playersList;
  final LeagueInstance leagueData;

  const GeneratePdfButton({
    super.key,
    required this.playersList,
    required this.leagueData,
  });

  @override
  State<GeneratePdfButton> createState() => _GeneratePdfButtonState();
}

class _GeneratePdfButtonState extends State<GeneratePdfButton> {
  bool loadingPdf = false;
  String sanitizeFileName(String fileName) {
    return fileName.replaceAll('/', '_');
  }

  @override
  Widget build(BuildContext context) {
    final LeaderboardPdfService pdfService = LeaderboardPdfService();
    return TextButton.icon(
      icon: loadingPdf
          ? const CircularProgressIndicator.adaptive()
          : const Icon(Icons.picture_as_pdf),
      style: TextButton.styleFrom(iconColor: context.appColors.secondary),
      label: Text(
        'PDF',
        style: context.appText.body
            .copyWith(fontWeight: FontWeight.bold)
            .copyWith(color: context.appColors.secondary),
      ),
      onPressed: () async {
        if (loadingPdf) {
          return;
        }
        setState(() {
          loadingPdf = true;
        });
        try {
          final data = await pdfService.createPdf(
            widget.playersList,
            widget.leagueData,
          );
          await pdfService.savePdfFile(
            sanitizeFileName('${widget.leagueData.title}_results'),
            data,
          );
        } catch (e) {
          // Handle or log the error
          if (kDebugMode) {
            print('Error generating PDF: $e');
          }
        } finally {
          setState(() {
            loadingPdf = false;
          });
        }
      },
    );
  }
}
