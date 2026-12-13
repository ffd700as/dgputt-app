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
            (file) =>
                !file.path.contains(
                  '${Platform.pathSeparator}design_system${Platform.pathSeparator}',
                ) &&
                !file.path.endsWith(
                  '${Platform.pathSeparator}constants${Platform.pathSeparator}constants.dart',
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
    if (normalized.endsWith('lib/constants/constants.dart')) {
      return;
    }

    final originalContent = file.readAsStringSync();
    final parseResult = parseFile(
      path: file.path,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );

    final visitor = _RemainingColorVisitor();
    parseResult.unit.accept(visitor);

    if (!visitor.hasChanges) {
      return;
    }

    var updatedContent = _applyEdits(originalContent, visitor.edits);

    if (visitor.needsAppThemeImport) {
      updatedContent = _ensureImport(
        updatedContent,
        "import 'package:dgputt/design_system/app_theme_extension.dart';",
      );
    }

    if (updatedContent != originalContent) {
      file.writeAsStringSync(updatedContent);
      stdout.writeln('Updated ${file.path}');
    }
  }
}

class _RemainingColorVisitor extends RecursiveAstVisitor<void> {
  final List<_Edit> edits = [];
  final Set<InstanceCreationExpression> _updatedConstCreations = {};
  bool needsAppThemeImport = false;

  bool get hasChanges => edits.isNotEmpty;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    super.visitSimpleIdentifier(node);

    final mapping = _colorMappings[node.name];
    if (mapping == null) {
      return;
    }

    if (!_hasContextParameter(node)) {
      return;
    }

    _dropConstIfNeeded(node);

    needsAppThemeImport = true;
    edits.add(_Edit(node.offset, node.end, 'context.appColors.$mapping'));
  }

  bool _hasContextParameter(AstNode node) {
    AstNode? current = node;
    while (current != null) {
      FormalParameterList? params;
      if (current is FunctionExpression) {
        params = current.parameters;
      } else if (current is MethodDeclaration) {
        params = current.parameters;
      } else if (current is ConstructorDeclaration) {
        params = current.parameters;
      } else if (current is FunctionDeclaration) {
        params = current.functionExpression.parameters;
      }

      if (params != null) {
        for (final param in params.parameters) {
          final name = _parameterName(param);
          if (name == 'context') {
            final typeName = _parameterTypeName(param);
            if (typeName == null || typeName.contains('BuildContext')) {
              return true;
            }
          }
        }
      }

      current = current.parent;
    }
    return false;
  }

  String? _parameterName(FormalParameter parameter) {
    if (parameter is DefaultFormalParameter) {
      return _parameterName(parameter.parameter);
    }
    if (parameter is SimpleFormalParameter) {
      return parameter.name?.lexeme;
    }
    if (parameter is FieldFormalParameter) {
      return parameter.name.lexeme;
    }
    if (parameter is FunctionTypedFormalParameter) {
      return parameter.name.lexeme;
    }
    return null;
  }

  String? _parameterTypeName(FormalParameter parameter) {
    if (parameter is DefaultFormalParameter) {
      return _parameterTypeName(parameter.parameter);
    }
    if (parameter is SimpleFormalParameter) {
      return parameter.type?.toSource();
    }
    if (parameter is FunctionTypedFormalParameter) {
      return parameter.returnType?.toSource();
    }
    return null;
  }

  void _dropConstIfNeeded(AstNode node) {
    final creation = node.thisOrAncestorOfType<InstanceCreationExpression>();
    if (creation == null) {
      return;
    }
    final keyword = creation.keyword;
    if (keyword == null || keyword.lexeme != 'const') {
      return;
    }
    if (_updatedConstCreations.contains(creation)) {
      return;
    }
    _updatedConstCreations.add(creation);
    edits.add(_Edit(keyword.offset, keyword.end, ''));
  }
}

const Map<String, String> _colorMappings = {
  'kBackgroundC': 'background',
  'kWhiteC': 'surface',
  'kTextC': 'textPrimary',
  'kAppBarTC': 'textMuted',
  'kPrimaryC': 'primary',
  'kRedC': 'error',
  'kGreenC': 'success',
  'kDarkBlueC': 'ctaPrimary',
  'context.appColors.secondary': 'secondary',
  'kOrangeC': 'warning',
  'kLinkC': 'link',
};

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
