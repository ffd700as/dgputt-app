import 'dart:typed_data';
import 'dart:io';

import 'package:dgputt/models/league_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_file/open_file.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class LeaderboardPdfService {
  Future<Uint8List> createPdf(
    List<Map<String, dynamic>> players,
    LeagueInstance league,
  ) async {
    final pdf = pw.Document();
    // Every row carries the same count, worked out from the league's rounds.
    // Null when every round counts, as with a single format picked.
    final int? validRoundsOrNull = players.isEmpty
        ? null
        : players.first['validRounds'] as int?;
    final int validRounds = validRoundsOrNull ?? 0;
    final int leagueRounds = players.isEmpty
        ? 0
        : (players.first['leagueRounds'] as int?) ?? 0;

    // Load base font Roboto
    final baseFontAsset = await rootBundle.load(
      "assets/fonts/Roboto-Regular.ttf",
    );
    final baseFont = pw.Font.ttf(baseFontAsset.buffer.asByteData());

    // Load Emoji supported font
    final notoColorEmojiFontAsset = await rootBundle.load(
      "assets/fonts/NotoColorEmoji-Regular.ttf",
    );
    final notoColorEmojiFont = pw.Font.ttf(
      notoColorEmojiFontAsset.buffer.asByteData(),
    );

    // Load NotoSansJP font
    final notoSansJPFontAsset = await rootBundle.load(
      "assets/fonts/NotoSansJP-VariableFont_wght.ttf",
    );
    final notoSansJPFont = pw.Font.ttf(notoSansJPFontAsset.buffer.asByteData());

    List<pw.Font> fallBackFonts = [notoColorEmojiFont, notoSansJPFont];

    // Prepare table data
    final List<List<String>> tableData = [
      <String>['Pos.', 'Player', 'Avg. score', 'H%', 'Rounds', 'Sum'],
    ];

    for (var player in players) {
      int rounds = int.tryParse(player['rounds'].toString()) ?? 0;
      bool isLessRounds = rounds < validRounds;

      List<String> rowData = [
        player['pos'].toString(),
        player['player'],
        '${player['avgHits'].toStringAsFixed(0)}',
        '${player['overallHitPercent'].toStringAsFixed(1)}%',
        rounds.toString(),
        isLessRounds
            ? '${player['bestRounds'].toString()}*'
            : player['bestRounds'].toString(),
      ];

      tableData.add(rowData);
    }

    final logo = (await rootBundle.load("assets/images/dgp_logo.png")).buffer
        .asUint8List();

    final footerImage = (await rootBundle.load(
      "assets/images/dgputt_colors.png",
    )).buffer.asUint8List();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(
          base: baseFont,
          fontFallback: fallBackFonts,
        ),
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.center,
            margin: const pw.EdgeInsets.only(top: 1.0 * PdfPageFormat.cm),
            child: pw.Image(pw.MemoryImage(footerImage), height: 20),
          );
        },
        build: (pw.Context context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Putting League hosted in dgputt'),
                  pw.Text(
                    'Get dgputt at dgputt.app',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.Container(
                width: 50,
                height: 50,
                decoration: pw.BoxDecoration(
                  borderRadius: pw.BorderRadius.circular(100),
                ),
                child: pw.ClipOval(
                  child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.cover),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            league.title!,
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor(
                Theme.of(context as BuildContext).appColors.secondary.r / 255.0,
                Theme.of(context as BuildContext).appColors.secondary.g / 255.0,
                Theme.of(context as BuildContext).appColors.secondary.b / 255.0,
              ),
            ),
          ),
          pw.SizedBox(height: 1),
          pw.Text(
            validRoundsOrNull == null
                ? 'The Leaderboard is based on all rounds'
                : validRounds >= leagueRounds
                ? 'The Leaderboard is based on all $leagueRounds rounds'
                : 'The Leaderboard is based on each players $validRounds best rounds out of $leagueRounds',
            style: const pw.TextStyle(fontSize: 12),
          ),
          if (validRoundsOrNull != null) ...[
            pw.SizedBox(height: 1),
            pw.Text(
              '* = less than $validRounds rounds',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ],
          pw.SizedBox(height: 1),
          pw.TableHelper.fromTextArray(
            context: context,
            data: tableData,
            cellStyle: pw.TextStyle(
              font: baseFont,
              fontFallback: fallBackFonts,
            ),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 2,
            ),
            columnWidths: {
              0: const pw.FixedColumnWidth(15),
              2: const pw.FixedColumnWidth(20),
              3: const pw.FixedColumnWidth(20),
              4: const pw.FixedColumnWidth(20),
              5: const pw.FixedColumnWidth(20),
            },
            cellAlignments: {
              0: pw.Alignment.center,
              2: pw.Alignment.center,
              3: pw.Alignment.center,
              4: pw.Alignment.center,
              5: pw.Alignment.center,
            },
          ),
        ],
      ),
    );

    return pdf.save();
  }

  Future<void> savePdfFile(String fileName, Uint8List byteList) async {
    final output = await getTemporaryDirectory();
    var filePath = "${output.path}/$fileName.pdf";
    final file = File(filePath);
    await file.writeAsBytes(byteList);
    await OpenFile.open(filePath);
  }
}
