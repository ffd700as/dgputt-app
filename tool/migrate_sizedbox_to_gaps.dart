import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

void main(List<String> args) {
  final files = <File>[];
  if (args.isNotEmpty) {
    for (final path in args) {
      final file = File(path);
      if (file.existsSync()) {
        files.add(file);
      } else {
        stderr.writeln('File not found: $path');
      }
    }
  } else {
    final libDir = Directory('lib');
    if (!libDir.existsSync()) {
      stderr.writeln('lib/ directory not found');
      exitCode = 1;
      return;
    }

    files.addAll(
      libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .where(
            (file) => !file.path.contains(
              '${Platform.pathSeparator}design_system${Platform.pathSeparator}',
            ),
          ),
    );
  }

  for (final file in files) {
    final migrator = _SizedBoxMigrator(file);
    migrator.process();
  }
}

class _SizedBoxMigrator {
  _SizedBoxMigrator(this.file);

  final File file;

  void process() {
    if (_shouldSkip(file.path)) {
      return;
    }

    final originalContent = file.readAsStringSync();
    final parseResult = parseFile(
      path: file.path,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );

    final visitor = _SizedBoxVisitor(originalContent);
    parseResult.unit.accept(visitor);

    if (!visitor.hasChanges) {
      return;
    }

    var updatedContent = _applyEdits(originalContent, visitor.edits);

    if (visitor.needsVerticalGapImport) {
      updatedContent = _ensureImport(
        updatedContent,
        "import 'package:dgputt/design_system/vertical_gap.dart';",
      );
    }

    if (visitor.needsHorizontalGapImport) {
      updatedContent = _ensureImport(
        updatedContent,
        "import 'package:dgputt/design_system/horizontal_gap.dart';",
      );
    }

    if (updatedContent != originalContent) {
      file.writeAsStringSync(updatedContent);
      stdout.writeln('Updated ${file.path}');
    }
  }

  bool _shouldSkip(String path) {
    final normalized = path.replaceAll('\\', '/');
    if (!normalized.endsWith('.dart')) {
      return true;
    }
    if (normalized.contains('lib/design_system/')) {
      return true;
    }
    return false;
  }
}

class _SizedBoxVisitor extends RecursiveAstVisitor<void> {
  _SizedBoxVisitor(this.source);

  final String source;
  final List<_Edit> edits = [];
  bool needsVerticalGapImport = false;
  bool needsHorizontalGapImport = false;

  bool get hasChanges => edits.isNotEmpty;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    super.visitInstanceCreationExpression(node);

    final constructorName = node.constructorName;
    final typeName = constructorName.type.name2.lexeme;
    if (typeName != 'SizedBox') {
      return;
    }
    if (constructorName.name != null) {
      // Skip named constructors like SizedBox.expand.
      return;
    }

    final args = node.argumentList.arguments;
    if (args.isEmpty) {
      return;
    }

    NamedExpression? heightArg;
    NamedExpression? widthArg;
    for (final arg in args) {
      if (arg is NamedExpression) {
        if (arg.name.label.name == 'height') {
          heightArg = arg;
        } else if (arg.name.label.name == 'width') {
          widthArg = arg;
        } else if (arg.name.label.name == 'child') {
          return;
        }
      } else {
        // Skip if there are positional arguments (width/height should be named).
        return;
      }
    }

    final hasHeight = heightArg != null;
    final hasWidth = widthArg != null;
    if (hasHeight == hasWidth) {
      // Either both or neither are set; skip.
      return;
    }

    final targetArg = hasHeight ? heightArg : widthArg!;
    final literal = _numericLiteral(targetArg.expression);
    if (literal == null) {
      return;
    }

    final isConst = node.keyword?.lexeme == 'const';
    final replacement = _gapReplacement(
      hasHeight: hasHeight,
      value: literal,
      isConst: isConst,
    );
    if (replacement == null) {
      return;
    }

    edits.add(_Edit(node.offset, node.end, replacement));
  }

  double? _numericLiteral(Expression expression) {
    if (expression is DoubleLiteral) {
      return expression.value;
    }
    if (expression is IntegerLiteral) {
      return expression.value?.toDouble();
    }
    return null;
  }

  String? _gapReplacement({
    required bool hasHeight,
    required double value,
    required bool isConst,
  }) {
    final className = hasHeight ? 'VerticalGap' : 'HorizontalGap';
    final constructor = _mappingFor(value);
    final replacement = '$className.$constructor';

    if (hasHeight) {
      needsVerticalGapImport = true;
    } else {
      needsHorizontalGapImport = true;
    }

    if (isConst) {
      return 'const $replacement';
    }
    return replacement;
  }

  String _mappingFor(double value) {
    const candidates = [4.0, 8.0, 16.0, 24.0, 32.0];
    double best = candidates.first;
    double bestDistance = (value - best).abs();

    for (final candidate in candidates.skip(1)) {
      final distance = (value - candidate).abs();
      if (distance < bestDistance ||
          (distance == bestDistance && candidate > best)) {
        best = candidate;
        bestDistance = distance;
      }
    }

    switch (best.toInt()) {
      case 4:
        return 'tiny()';
      case 8:
        return 'small()';
      case 16:
        return 'medium()';
      case 24:
        return 'large()';
      case 32:
      default:
        return 'xLarge()';
    }
  }
}

class _Edit {
  _Edit(this.start, this.end, this.replacement);

  final int start;
  final int end;
  final String replacement;
}

String _applyEdits(String source, List<_Edit> edits) {
  final sorted = edits.toList()..sort((a, b) => b.start.compareTo(a.start));
  var updated = source;
  for (final edit in sorted) {
    updated = updated.replaceRange(edit.start, edit.end, edit.replacement);
  }
  return updated;
}

String _ensureImport(String content, String importLine) {
  if (content.contains(importLine)) {
    return content;
  }

  final importPattern = RegExp(r'^import .+;$', multiLine: true);
  final matches = importPattern.allMatches(content).toList();
  if (matches.isEmpty) {
    return '$importLine\n$content';
  }

  final lastMatch = matches.last;
  final insertionIndex = lastMatch.end;
  final before = content.substring(0, insertionIndex);
  final after = content.substring(insertionIndex);
  return '$before\n$importLine$after';
}
