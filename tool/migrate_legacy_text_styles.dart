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
          .where((file) => !file.path.endsWith('constants/constants.dart')),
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
    final originalContent = file.readAsStringSync();
    final parseResult = parseFile(
      path: file.path,
      featureSet: FeatureSet.latestLanguageVersion(),
      throwIfDiagnostics: false,
    );

    final enableStyleReferences = !file.path.endsWith(
      'design_system/app_text_theme.dart',
    );
    final visitor = _LegacyTextVisitor(
      originalContent,
      enableStyleReferences: enableStyleReferences,
    );
    parseResult.unit.accept(visitor);

    if (!visitor.hasChanges) {
      return;
    }

    var updatedContent = _applyEdits(originalContent, visitor.edits);

    if (visitor.needsAppTextImport) {
      updatedContent = _ensureImport(
        updatedContent,
        "import 'package:dgputt/design_system/app_text.dart';",
      );
    }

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

class _LegacyTextVisitor extends RecursiveAstVisitor<void> {
  _LegacyTextVisitor(this.source, {required this.enableStyleReferences});

  final String source;
  final bool enableStyleReferences;
  final List<_Edit> edits = [];
  bool needsAppTextImport = false;
  bool needsAppThemeImport = false;

  bool get hasChanges => edits.isNotEmpty;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    super.visitInstanceCreationExpression(node);

    final constructorName = node.constructorName;
    final typeName = constructorName.type.name2.lexeme;
    if (typeName != 'Text') {
      return;
    }
    if (constructorName.name != null) {
      // Skip named constructors such as Text.rich.
      return;
    }
    _convert(node, node.argumentList);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);

    if (node.target != null) {
      return;
    }
    if (node.methodName.name != 'Text') {
      return;
    }
    if (node.typeArguments != null) {
      return;
    }

    _convert(node, node.argumentList);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    super.visitSimpleIdentifier(node);

    if (!enableStyleReferences) {
      return;
    }

    final mapping = _styleMappings[node.name];
    if (mapping == null) {
      return;
    }

    final replacement = _buildStyleReference(node, mapping);
    if (replacement == null) {
      return;
    }

    needsAppThemeImport = true;
    edits.add(_Edit(node.offset, node.end, replacement));
  }

  String? _buildStyleReference(AstNode node, _LegacyStyleMapping mapping) {
    final contextName = _contextNameFor(node);
    final base = "Theme.of($contextName).appText.${mapping.factory}";
    final overrides = <String>[];
    if (mapping.fontWeightLiteral != null) {
      overrides.add('fontWeight: ${mapping.fontWeightLiteral}');
    }
    if (mapping.colorExpression != null) {
      overrides.add(
        'color: ${mapping.colorExpression!.replaceAll('context', contextName)}',
      );
    }

    if (overrides.isEmpty) {
      return base;
    }

    return '$base.copyWith(${overrides.join(', ')})';
  }

  String _contextNameFor(AstNode node) {
    AstNode? current = node;
    while (current != null) {
      if (current is FunctionExpression) {
        final name = _contextFromParameters(current.parameters);
        if (name != null) {
          return name;
        }
      } else if (current is MethodDeclaration) {
        final name = _contextFromParameters(current.parameters);
        if (name != null) {
          return name;
        }
      } else if (current is ConstructorDeclaration) {
        final name = _contextFromParameters(current.parameters);
        if (name != null) {
          return name;
        }
      }
      current = current.parent;
    }
    return 'context';
  }

  String? _contextFromParameters(FormalParameterList? parameters) {
    if (parameters == null) {
      return null;
    }
    for (final param in parameters.parameters) {
      final identifier = _parameterName(param);
      if (identifier == null) {
        continue;
      }
      final lower = identifier.toLowerCase();
      final typeName = _parameterTypeName(param);
      final typeMatches =
          typeName == 'BuildContext' ||
          typeName == 'BuildContext?' ||
          typeName == 'BuildContext /*?*/';
      final nameMatches = lower == 'context' || lower.startsWith('ctx');
      if (typeMatches || nameMatches) {
        return identifier;
      }
    }
    return null;
  }

  String? _parameterName(FormalParameter parameter) {
    if (parameter is DefaultFormalParameter) {
      return _parameterName(parameter.parameter);
    } else if (parameter is SimpleFormalParameter) {
      return parameter.name?.lexeme;
    } else if (parameter is FieldFormalParameter) {
      return parameter.name.lexeme;
    } else if (parameter is FunctionTypedFormalParameter) {
      return parameter.name.lexeme;
    }
    return null;
  }

  String? _parameterTypeName(FormalParameter parameter) {
    if (parameter is DefaultFormalParameter) {
      return _parameterTypeName(parameter.parameter);
    } else if (parameter is SimpleFormalParameter) {
      return parameter.type?.toSource();
    } else if (parameter is FunctionTypedFormalParameter) {
      return parameter.returnType?.toSource();
    }
    return null;
  }

  void _convert(AstNode node, ArgumentList argumentList) {
    final args = argumentList.arguments;
    if (args.isEmpty) {
      return;
    }

    Expression? textArgument;
    final Map<String, Expression> namedArgs = {};
    for (final arg in args) {
      if (arg is NamedExpression) {
        final name = arg.name.label.name;
        namedArgs[name] = arg.expression;
      } else {
        textArgument ??= arg;
      }
    }

    if (textArgument == null) {
      return;
    }

    final styleExpression = namedArgs['style'];
    if (styleExpression == null) {
      return;
    }

    final styleName = _extractIdentifier(styleExpression);
    if (styleName == null) {
      return;
    }

    final mapping = _styleMappings[styleName];
    if (mapping == null) {
      return;
    }

    // Only handle supported named arguments for now.
    const supportedNames = {'key', 'textAlign', 'maxLines', 'overflow'};
    for (final name in namedArgs.keys) {
      if (name == 'style') {
        continue;
      }
      if (!supportedNames.contains(name)) {
        return;
      }
    }

    final buffer = StringBuffer();
    final positionalText = textArgument.toSource();
    final namedParts = <String>[];

    needsAppTextImport = true;
    final indent = _indentFor(node.offset);
    final contextName = _contextNameFor(node);

    if (namedArgs.containsKey('key')) {
      namedParts.add('key: ${namedArgs['key']!.toSource()}');
    }
    if (namedArgs.containsKey('textAlign')) {
      namedParts.add('textAlign: ${namedArgs['textAlign']!.toSource()}');
    }
    if (namedArgs.containsKey('maxLines')) {
      namedParts.add('maxLines: ${namedArgs['maxLines']!.toSource()}');
    }
    if (namedArgs.containsKey('overflow')) {
      namedParts.add('overflow: ${namedArgs['overflow']!.toSource()}');
    }

    if (mapping.fontWeightLiteral != null) {
      namedParts.add('fontWeight: ${mapping.fontWeightLiteral}');
    }

    if (mapping.colorExpression != null) {
      final colorExpr = mapping.colorExpression!.replaceAll(
        'context',
        contextName,
      );
      namedParts.add('color: $colorExpr');
      needsAppThemeImport = true;
    }

    final hasNamed = namedParts.isNotEmpty;
    if (!hasNamed) {
      buffer.write('AppText.${mapping.factory}($positionalText)');
    } else {
      buffer.write('AppText.${mapping.factory}(\n');
      buffer.write('$indent  $positionalText,\n');
      for (final part in namedParts) {
        buffer.write('$indent  $part,\n');
      }
      buffer.write('$indent)');
    }

    edits.add(_Edit(node.offset, node.end, buffer.toString()));
  }

  String? _extractIdentifier(Expression expression) {
    if (expression is SimpleIdentifier) {
      return expression.name;
    }
    if (expression is ParenthesizedExpression) {
      return _extractIdentifier(expression.expression);
    }
    return null;
  }

  String _indentFor(int offset) {
    final lineStart = source.lastIndexOf('\n', offset - 1);
    final start = lineStart == -1 ? 0 : lineStart + 1;
    final buffer = StringBuffer();
    for (var i = start; i < source.length; i++) {
      final char = source[i];
      if (char == ' ' || char == '\t') {
        buffer.write(char);
      } else {
        break;
      }
    }
    return buffer.toString();
  }
}

class _LegacyStyleMapping {
  const _LegacyStyleMapping({
    required this.factory,
    this.fontWeightLiteral,
    this.colorExpression,
  });

  final String factory;
  final String? fontWeightLiteral;
  final String? colorExpression;
}

const Map<String, _LegacyStyleMapping> _styleMappings = {
  'kTitleT': _LegacyStyleMapping(factory: 'heading1'),
  'kHeaderT': _LegacyStyleMapping(factory: 'heading2'),
  'kIntroT': _LegacyStyleMapping(factory: 'body'),
  'kBoldIntroT': _LegacyStyleMapping(
    factory: 'body',
    fontWeightLiteral: 'FontWeight.bold',
  ),
  'kSubtitleT': _LegacyStyleMapping(factory: 'bodySmall'),
  'kBoldSubtitleT': _LegacyStyleMapping(
    factory: 'bodySmall',
    fontWeightLiteral: 'FontWeight.bold',
  ),
  'kSmallT': _LegacyStyleMapping(factory: 'label'),
  'kWhiteTitleT': _LegacyStyleMapping(
    factory: 'heading1',
    colorExpression: 'context.appColors.onSecondary',
  ),
  'kWhiteHeaderT': _LegacyStyleMapping(
    factory: 'heading2',
    colorExpression: 'context.appColors.onSecondary',
  ),
  'kWhiteIntroT': _LegacyStyleMapping(
    factory: 'body',
    colorExpression: 'context.appColors.onSecondary',
  ),
  'kWhiteBoldIntroT': _LegacyStyleMapping(
    factory: 'body',
    fontWeightLiteral: 'FontWeight.bold',
    colorExpression: 'context.appColors.onSecondary',
  ),
  'kWhiteSubtitleT': _LegacyStyleMapping(
    factory: 'bodySmall',
    colorExpression: 'context.appColors.onSecondary',
  ),
  'kWhiteBoldSubtitleT': _LegacyStyleMapping(
    factory: 'bodySmall',
    fontWeightLiteral: 'FontWeight.bold',
    colorExpression: 'context.appColors.onSecondary',
  ),
  'kWhiteSmallT': _LegacyStyleMapping(
    factory: 'label',
    colorExpression: 'context.appColors.onSecondary',
  ),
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
