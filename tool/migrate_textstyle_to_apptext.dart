import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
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

    final visitor = _TextStyleVisitor();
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

    if (updatedContent != originalContent) {
      file.writeAsStringSync(updatedContent);
      stdout.writeln('Updated ${file.path}');
    }
  }
}

class _TextStyleVisitor extends RecursiveAstVisitor<void> {
  final List<_Edit> edits = [];
  final Set<AstNode> _droppedConstContexts = {};
  bool needsAppTextImport = false;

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
      // Skip named constructors like Text.rich.
      return;
    }
    _convert(node);
  }

  void _convert(InstanceCreationExpression textExpr) {
    final args = textExpr.argumentList.arguments;
    if (args.isEmpty) {
      return;
    }

    Expression? textArgument;
    final namedArgs = <String, Expression>{};
    for (final arg in args) {
      if (arg is NamedExpression) {
        namedArgs[arg.name.label.name] = arg.expression;
      } else {
        textArgument ??= arg;
      }
    }

    if (textArgument == null) {
      return;
    }

    if (!_hasContextParameter(textExpr)) {
      return;
    }

    final styleExpr = namedArgs['style'];
    final styleInfo = _extractStyleInfo(styleExpr);
    final factory = styleInfo.factoryName ?? 'body';
    final buffer = StringBuffer();
    buffer.write('AppText.$factory(');
    buffer.write(textArgument.toSource());
    buffer.write(', context: context');

    final allowedArgs = ['key', 'textAlign', 'maxLines', 'overflow'];
    for (final name in allowedArgs) {
      final value = namedArgs[name];
      if (value != null) {
        buffer.write(', $name: ${value.toSource()}');
      }
    }

    if (styleInfo.fontWeight != null) {
      buffer.write(', fontWeight: ${styleInfo.fontWeight}');
    }
    if (styleInfo.color != null) {
      buffer.write(', color: ${styleInfo.color}');
    }

    buffer.write(')');

    _dropConstIfNeeded(textExpr);
    needsAppTextImport = true;
    edits.add(_Edit(textExpr.offset, textExpr.end, buffer.toString()));
  }

  _StyleInfo _extractStyleInfo(Expression? expression) {
    if (expression == null) {
      return const _StyleInfo();
    }

    final simple = _parseSimpleTextStyle(expression);
    if (simple != null) {
      return simple;
    }

    final copyWith = _parseCopyWithStyle(expression);
    if (copyWith != null) {
      return copyWith;
    }

    return const _StyleInfo();
  }

  _StyleInfo? _parseSimpleTextStyle(Expression expression) {
    Expression? actual = expression;
    if (expression is NamedExpression) {
      actual = expression.expression;
    }
    if (actual is! InstanceCreationExpression) {
      return null;
    }
    final constructorName = actual.constructorName;
    final typeName = constructorName.type.name2.lexeme;
    if (typeName != 'TextStyle') {
      return null;
    }
    if (constructorName.name != null) {
      return null;
    }

    double? fontSize;
    String? fontWeight;
    String? color;

    for (final arg in actual.argumentList.arguments) {
      if (arg is! NamedExpression) {
        return null;
      }
      final name = arg.name.label.name;
      final value = arg.expression;
      switch (name) {
        case 'fontSize':
          final literal = _numericLiteral(value);
          if (literal == null) {
            return const _StyleInfo();
          }
          fontSize = literal;
          break;
        case 'fontWeight':
          fontWeight = value.toSource();
          break;
        case 'color':
          color = value.toSource();
          break;
        default:
          return const _StyleInfo();
      }
    }

    final factory = fontSize != null ? _factoryForSize(fontSize) : null;
    return _StyleInfo(
      factoryName: factory,
      fontWeight: fontWeight,
      color: color,
    );
  }

  _StyleInfo? _parseCopyWithStyle(Expression expression) {
    if (expression is NamedExpression) {
      return _parseCopyWithStyle(expression.expression);
    }
    if (expression is! MethodInvocation) {
      return null;
    }
    if (expression.methodName.name != 'copyWith') {
      return null;
    }

    String? fontWeight;
    String? color;

    for (final arg in expression.argumentList.arguments) {
      if (arg is! NamedExpression) {
        continue;
      }
      final name = arg.name.label.name;
      final value = arg.expression;
      switch (name) {
        case 'fontWeight':
          fontWeight = value.toSource();
          break;
        case 'color':
          color = value.toSource();
          break;
      }
    }

    return _StyleInfo(fontWeight: fontWeight, color: color);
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

  String? _factoryForSize(double fontSize) {
    const mapping = {
      32: 'heading1',
      22: 'heading2',
      16: 'body',
      12: 'bodySmall',
      8: 'label',
    };

    final truncated = fontSize.truncateToDouble();
    if (fontSize != truncated) {
      return null;
    }

    return mapping[truncated.toInt()];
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

  void _dropConstIfNeeded(AstNode start) {
    AstNode? current = start;
    while (current != null) {
      Token? keyword;
      if (current is InstanceCreationExpression) {
        keyword = current.keyword;
      } else if (current is ListLiteral) {
        keyword = current.constKeyword;
      } else if (current is SetOrMapLiteral) {
        keyword = current.constKeyword;
      }

      if (keyword != null && !_droppedConstContexts.contains(current)) {
        _droppedConstContexts.add(current);
        edits.add(_Edit(keyword.offset, keyword.end, ''));
      }

      current = current.parent;
    }
  }
}

class _StyleInfo {
  const _StyleInfo({this.factoryName, this.fontWeight, this.color});

  final String? factoryName;
  final String? fontWeight;
  final String? color;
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
