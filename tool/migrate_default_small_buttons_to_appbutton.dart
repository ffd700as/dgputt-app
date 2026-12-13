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
    final migrator = _FileMigrator(file);
    migrator.process();
  }
}

class _FileMigrator {
  _FileMigrator(this.file);

  final File file;

  void process() {
    final normalized = file.path.replaceAll('\\', '/');
    if (!normalized.endsWith('.dart')) {
      return;
    }
    if (normalized.contains('lib/design_system/')) {
      return;
    }

    final originalContent = file.readAsStringSync();
    final parseResult = parseFile(
      path: file.path,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );

    final visitor = _DefaultSmallButtonVisitor();
    parseResult.unit.accept(visitor);

    if (!visitor.hasChanges) {
      return;
    }

    var updatedContent = _applyEdits(originalContent, visitor.edits);

    if (visitor.needsAppButtonImport) {
      updatedContent = _ensureImport(
        updatedContent,
        "import 'package:dgputt/design_system/app_button.dart';",
      );
    }

    if (updatedContent != originalContent) {
      file.writeAsStringSync(updatedContent);
      stdout.writeln('Updated ${file.path}');
    }
  }
}

class _DefaultSmallButtonVisitor extends RecursiveAstVisitor<void> {
  final List<_Edit> edits = [];
  bool needsAppButtonImport = false;

  bool get hasChanges => edits.isNotEmpty;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);

    if (node.target != null) {
      return;
    }

    final name = node.methodName.name;
    if (name != 'DefaultSmallButton' && name != 'DefaultSmallLoadingButton') {
      return;
    }

    final replacement = name == 'DefaultSmallButton'
        ? _rewriteSmallButton(node.argumentList.arguments)
        : _rewriteSmallLoadingButton(node.argumentList.arguments);
    if (replacement == null) {
      return;
    }

    needsAppButtonImport = true;
    edits.add(_Edit(node.offset, node.end, replacement));
  }

  String? _rewriteSmallButton(NodeList<Expression> arguments) {
    final args = _ArgumentParser(arguments);
    final label = args.expressionFor('text');
    final icon = args.expressionFor('icon');
    final width = args.expressionFor('width');
    final disabled = args.expressionFor('disabled');
    final press = args.expressionFor('press');

    final onPressed = _buildOnPressed(disabled, press);

    final buttonBuffer = StringBuffer()
      ..writeln('AppButton.primary(')
      ..writeln('  label: ${label?.toSource() ?? "''"},')
      ..writeln('  onPressed: $onPressed,')
      ..writeln('  isLoading: false,');

    if (icon != null) {
      buttonBuffer.writeln('  icon: ${icon.toSource()},');
    }

    buttonBuffer.write(')');

    final button = buttonBuffer.toString();

    if (width != null) {
      return 'SizedBox(\n  width: ${width.toSource()},\n  child: $button,\n)';
    }

    return button;
  }

  String? _rewriteSmallLoadingButton(NodeList<Expression> arguments) {
    final args = _ArgumentParser(arguments);
    final width = args.expressionFor('width');

    const button = '''
AppButton.primary(
  label: '',
  onPressed: null,
  isLoading: true,
)''';

    if (width != null) {
      return 'SizedBox(\n  width: ${width.toSource()},\n  child: $button,\n)';
    }

    return button;
  }

  String _buildOnPressed(Expression? disabled, Expression? press) {
    if (press == null) {
      return 'null';
    }

    if (disabled == null) {
      return '(${press.toSource()}) as void Function()?';
    }

    final condition = '(${disabled.toSource()}) == true';
    final handler = '(${press.toSource()}) as void Function()?';
    return '$condition ? null : $handler';
  }
}

class _ArgumentParser {
  _ArgumentParser(this.arguments);

  final NodeList<Expression> arguments;

  Expression? expressionFor(String name) {
    for (final arg in arguments) {
      if (arg is NamedExpression && arg.name.label.name == name) {
        return arg.expression;
      }
    }
    return null;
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
