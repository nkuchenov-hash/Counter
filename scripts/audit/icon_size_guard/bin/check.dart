import 'dart:io';
import 'dart:math' as math;
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// Parse Dart, not textual comments. Verify literals, shared constants,
/// conditional branches, owner getters and supported derived expressions.
class SourceUnit {
  SourceUnit(this.path, this.ast, this.lineInfo);
  final String path;
  final CompilationUnit ast;
  final dynamic lineInfo;
}

class Definition {
  Definition(this.source, this.expression);
  final SourceUnit source;
  final Expression expression;
}

class Definitions extends RecursiveAstVisitor<void> {
  Definitions(this.source, this.defs);
  final SourceUnit source;
  final Map<String, Definition> defs;
  String? owner;
  void add(String name, Expression? value) {
    if (value == null) return;
    if (owner != null) defs['$owner.$name'] = Definition(source, value);
    defs['${source.path}:$name'] = Definition(source, value);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final old = owner;
    owner = node.name.lexeme;
    super.visitClassDeclaration(node);
    owner = old;
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    // Local expressions can shadow another definition; don't resolve them
    // by name across the library. Locals must be reviewed or clamped at use.
    if (node.parent?.parent is FieldDeclaration ||
        node.parent?.parent is TopLevelVariableDeclaration) {
      add(node.name.lexeme, node.initializer);
      if (node.parent?.parent is TopLevelVariableDeclaration &&
          node.initializer != null) {
        defs.putIfAbsent(
          node.name.lexeme,
          () => Definition(source, node.initializer!),
        );
      }
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final body = node.body;
    if (node.isGetter && body is ExpressionFunctionBody) {
      add(node.name.lexeme, body.expression);
    }
    super.visitMethodDeclaration(node);
  }
}

class Evaluator {
  Evaluator(this.defs);
  final Map<String, Definition> defs;
  num? lower(Expression? expr, SourceUnit source, [Set<String>? seen]) {
    if (expr == null) return null;
    seen ??= {};
    if (expr is IntegerLiteral) return expr.value;
    if (expr is DoubleLiteral) return expr.value;
    if (expr is ParenthesizedExpression)
      return lower(expr.expression, source, seen);
    if (expr is ConditionalExpression) {
      final a = lower(expr.thenExpression, source, seen);
      final b = lower(expr.elseExpression, source, seen);
      return a != null && b != null ? math.min(a, b) : null;
    }
    if (expr is SwitchExpression) {
      final values = expr.cases
          .map((c) => lower(c.expression, source, seen))
          .toList();
      return values.isNotEmpty && values.every((v) => v != null)
          ? values.cast<num>().reduce(math.min)
          : null;
    }
    if (expr is BinaryExpression) {
      final a = lower(expr.leftOperand, source, seen);
      final b = lower(expr.rightOperand, source, seen);
      if (a == null || b == null) return null;
      return switch (expr.operator.lexeme) {
        '+' => a + b,
        '*' => a >= 0 && b >= 0 ? a * b : null,
        // A lower bound alone is insufficient to evaluate a-b or a/b.
        _ => null,
      };
    }
    if (expr is MethodInvocation &&
        expr.target?.toSource() == 'AppIconSizes' &&
        expr.methodName.name == 'atLeastMinimum') {
      return fromDefinition('AppIconSizes.minimum', source, seen);
    }
    if (expr is MethodInvocation &&
        [
          'WidgetStatePropertyAll',
          'MaterialStatePropertyAll',
        ].contains(expr.methodName.name) &&
        expr.argumentList.arguments.isNotEmpty) {
      return lower(expr.argumentList.arguments.first, source, seen);
    }
    if (expr is InstanceCreationExpression &&
        [
          'WidgetStatePropertyAll',
          'MaterialStatePropertyAll',
        ].contains(expr.constructorName.type.toSource().split('<').first) &&
        expr.argumentList.arguments.isNotEmpty) {
      return lower(expr.argumentList.arguments.first, source, seen);
    }
    if (expr is Identifier || expr is PropertyAccess) {
      final name = expr.toSource();
      return fromDefinition(name, source, seen);
    }
    return null;
  }

  num? fromDefinition(String name, SourceUnit source, Set<String> seen) {
    final key = defs.containsKey('${source.path}:$name')
        ? '${source.path}:$name'
        : name;
    final d = defs[key];
    if (d == null || seen.contains(key)) return null;
    return lower(d.expression, d.source, {...seen, key});
  }
}

class RenderCalls extends RecursiveAstVisitor<void> {
  RenderCalls(
    this.source,
    this.evaluator,
    this.minimum,
    this.failures,
    this.unknown,
  );
  final SourceUnit source;
  final Evaluator evaluator;
  final num minimum;
  final List<String> failures;
  final Set<String> unknown;
  int count = 0;

  void inspect(String name, ArgumentList args, AstNode node) {
    final named = <String, Expression>{
      for (final a in args.arguments.whereType<NamedExpression>())
        a.name.label.name: a.expression,
    };
    if (['InputChip', 'FilterChip'].contains(name) &&
        named['onDeleted'] != null &&
        named['onDeleted']!.toSource() != 'null' &&
        named['deleteIcon'] == null) {
      final line = source.lineInfo.getLocation(node.offset).lineNumber;
      failures.add(
        '${source.path}:$line $name inherits hardcoded 18dp delete icon; use AppRemovableChip or explicitly sized glyph.',
      );
    }
    final render = RegExp(
      r'(^|\.)(Icon|IconButton|IconThemeData|CategoryGlyph|CategorySvgIcon|AppTimezoneIcon|SvgPicture)(\.|$)',
    ).hasMatch(name);
    final specific = named.keys
        .where(
          (k) =>
              RegExp(
                r'(icon|glyph|chevron).*size',
                caseSensitive: false,
              ).hasMatch(k) ||
              (name == 'CategoryDepthLayout' && k == 'iconBrowse'),
        )
        .toSet();
    if (!render && specific.isEmpty) return;
    final keys = <String>{
      if (render) ...['size', 'iconSize', 'width', 'height'],
      ...specific,
    };
    count++;
    for (final key in keys) {
      final exp = named[key];
      if (exp == null) continue;
      var value = evaluator.lower(exp, source);
      // Quill base inputs are multiplied by iconButtonFactor by the pinned
      // toolbar package's actual Icon calls. They are not glyph dimensions.
      if (name == 'QuillToolbarBaseButtonOptions' && key == 'iconSize') {
        final factor = evaluator.lower(named['iconButtonFactor'], source);
        value = value == null || factor == null ? null : value * factor;
      }
      final signature = '${source.path}|$name|$key|${exp.toSource()}';
      final line = source.lineInfo.getLocation(node.offset).lineNumber;
      if (value == null) {
        unknown.add(signature);
      } else if (value < minimum) {
        failures.add(
          '${source.path}:$line $name.$key = ${exp.toSource()} (at least $value, expected >=$minimum)',
        );
      }
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    inspect(node.constructorName.toSource(), node.argumentList, node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    inspect(
      '${node.target == null ? '' : '${node.target!.toSource()}.'}${node.methodName.name}',
      node.argumentList,
      node,
    );
    super.visitMethodInvocation(node);
  }
}

/// Explicitly reviewed derived references whose bounds need tree/layout
/// tests. No blanket exemptions for local dynamic expressions.
const reviewedUnknown = <String>{
  'lib/features/settings/categories/category_row_widget.dart|CategoryGlyph|size|layout.iconBrowse',
  'lib/features/settings/categories/category_row_widget.dart|Icon|size|layout.addGlyphSize',
  // These are derived from the clamped CategoryDepthLayout constructor above.
  'lib/core/widgets/plan_time_task_card/plan_card_sections.dart|Icon|size|size',
  // Decorative category watermark: reference sizes >=102.68dp. Its
  // intentionally clipped painted surface is not an interactive UI glyph.
};
void main(List<String> argv) {
  final root = Directory(
    Directory(
      argv.isEmpty ? '../../..' : argv.first,
    ).resolveSymbolicLinksSync(),
  );
  final sources = <SourceUnit>[];
  for (final f
      in Directory('${root.path}/lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
          )) {
    final path = f.path.substring(root.path.length + 1).replaceAll('\\', '/');
    final u = parseString(
      content: f.readAsStringSync(),
      path: path,
      throwIfDiagnostics: false,
    );
    sources.add(SourceUnit(path, u.unit, u.lineInfo));
  }
  final defs = <String, Definition>{};
  for (final s in sources) {
    s.ast.accept(Definitions(s, defs));
  }
  final eval = Evaluator(defs);
  final owner = sources.firstWhere(
    (s) => s.path == 'lib/core/app_icon_sizes.dart',
  );
  final minimum = eval.fromDefinition('AppIconSizes.minimum', owner, {});
  if (minimum == null || minimum < 20) {
    stderr.writeln('AppIconSizes.minimum must be >=20');
    exit(1);
  }
  final failures = <String>[], unknown = <String>{};
  var count = 0;
  for (final s in sources) {
    final v = RenderCalls(s, eval, minimum, failures, unknown);
    s.ast.accept(v);
    count += v.count;
  }
  for (final u in unknown.difference(reviewedUnknown))
    failures.add(
      'Unverified expression $u; use AppIconSizes.atLeastMinimum or a constant.',
    );
  for (final u in reviewedUnknown.difference(unknown))
    failures.add('Stale review exception $u; remove after auditing.');
  if (failures.isNotEmpty) {
    stderr.writeln(failures.join('\n'));
    exit(1);
  }
  stdout.writeln(
    'icon_size_guard: OK ($count sites; ${unknown.length} reviewed bounded/decorative expressions)',
  );
}
