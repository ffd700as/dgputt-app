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
    if (_shouldSkip(file.path)) {
      return;
    }

    final originalContent = file.readAsStringSync();
    final parseResult = parseFile(
      path: file.path,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );

    final visitor = _LegacyColorVisitor(originalContent);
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

  bool _shouldSkip(String path) {
    final normalized = path.replaceAll('\\', '/');
    if (!normalized.endsWith('.dart')) {
      return true;
    }
    if (normalized.contains('lib/design_system/')) {
      return true;
    }
    if (normalized.endsWith('lib/constants/constants.dart')) {
      return true;
    }
    return false;
  }
}

class _LegacyColorVisitor extends RecursiveAstVisitor<void> {
  _LegacyColorVisitor(this.source);

  final String source;
  final List<_Edit> edits = [];
  bool needsAppThemeImport = false;

  bool get hasChanges => edits.isNotEmpty;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    super.visitSimpleIdentifier(node);

    final replacementField = _directColorMappings[node.name];
    if (replacementField == null) {
      return;
    }

    final contextName = _contextNameFor(node);
    if (contextName == null) {
      return;
    }

    if (_isInsideConstConstructor(node)) {
      return;
    }

    needsAppThemeImport = true;
    edits.add(
      _Edit(
        node.offset,
        node.end,
        'Theme.of($contextName).appColors.$replacementField',
      ),
    );
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_rewriteMethodInvocation(node)) {
      return;
    }
    super.visitMethodInvocation(node);
  }

  bool _rewriteMethodInvocation(MethodInvocation node) {
    if (_isInsideConstConstructor(node)) {
      return false;
    }

    final methodName = node.methodName.name;
    if (methodName != 'withValues' && methodName != 'withOpacity') {
      return false;
    }

    final target = node.target;
    if (target == null) {
      return false;
    }

    final baseName = _extractBaseName(target);
    if (baseName == null ||
        !_alphaAwareConstants.contains(baseName) ||
        node.argumentList.arguments.isEmpty) {
      return false;
    }

    final alpha = _alphaValue(node, methodName);
    if (alpha == null) {
      return false;
    }

    final replacementField = _alphaReplacementField(baseName, alpha);
    if (replacementField == null) {
      return false;
    }

    final contextName = _contextNameFor(node);
    if (contextName == null) {
      return false;
    }

    needsAppThemeImport = true;
    edits.add(
      _Edit(
        node.offset,
        node.end,
        'Theme.of($contextName).appColors.$replacementField',
      ),
    );
    return true;
  }

  double? _alphaValue(MethodInvocation node, String methodName) {
    if (methodName == 'withOpacity') {
      final args = node.argumentList.arguments;
      Expression? firstNonNamed;
      for (final arg in args) {
        if (arg is! NamedExpression) {
          firstNonNamed = arg;
          break;
        }
      }
      final expression = firstNonNamed;
      if (expression is DoubleLiteral) {
        return expression.value;
      }
      if (expression is IntegerLiteral) {
        return expression.value?.toDouble();
      }
      return null;
    }

    NamedExpression? namedArg;
    for (final arg
        in node.argumentList.arguments.whereType<NamedExpression>()) {
      if (arg.name.label.name == 'alpha') {
        namedArg = arg;
        break;
      }
    }
    if (namedArg == null) {
      return null;
    }

    final expression = namedArg.expression;
    if (expression is DoubleLiteral) {
      return expression.value;
    }
    if (expression is IntegerLiteral) {
      return expression.value?.toDouble();
    }
    return null;
  }

  String? _alphaReplacementField(String baseName, double alpha) {
    switch (baseName) {
      case 'kBackgroundC':
      case 'kWhiteC':
        return alpha <= 0.15 ? 'surfaceMuted' : 'surfaceMutedStrong';
      case 'kGreenC':
        return alpha <= 0.15 ? 'successMuted' : 'successMutedStrong';
      case 'kRedC':
        return 'errorMuted';
      default:
        return null;
    }
  }

  String? _extractBaseName(Expression expression) {
    if (expression is SimpleIdentifier) {
      return expression.name;
    }
    if (expression is PrefixedIdentifier) {
      return expression.identifier.name;
    }
    if (expression is PropertyAccess) {
      return _extractBaseName(expression.propertyName);
    }
    return null;
  }

  String? _contextNameFor(AstNode node) {
    AstNode? current = node;
    while (current != null) {
      FormalParameterList? parameters;
      if (current is FunctionExpression) {
        parameters = current.parameters;
      } else if (current is MethodDeclaration) {
        parameters = current.parameters;
      } else if (current is ConstructorDeclaration) {
        parameters = current.parameters;
      }

      if (parameters != null) {
        final contextParam = _contextParameterName(parameters);
        if (contextParam != null) {
          return contextParam;
        }
      }

      current = current.parent;
    }
    return null;
  }

  bool _isInsideConstConstructor(AstNode node) {
    final creation = node.thisOrAncestorOfType<InstanceCreationExpression>();
    if (creation == null) {
      return false;
    }
    final keyword = creation.keyword;
    if (keyword == null) {
      return false;
    }
    return keyword.lexeme == 'const';
  }

  String? _contextParameterName(FormalParameterList parameters) {
    for (final parameter in parameters.parameters) {
      final name = _parameterName(parameter);
      if (name == 'context') {
        return name;
      }
    }
    return null;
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
}

const Map<String, String> _directColorMappings = {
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

const Set<String> _alphaAwareConstants = {
  'kBackgroundC',
  'kWhiteC',
  'kGreenC',
  'kRedC',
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
