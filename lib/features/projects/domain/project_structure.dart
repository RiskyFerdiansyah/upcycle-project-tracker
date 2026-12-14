import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';

final class ProjectMaterial {
  const ProjectMaterial({
    required this.name,
    required this.quantity,
    required this.unit,
    this.id,
  });

  final String name;
  final num quantity;
  final String unit;
  final String? id;

  factory ProjectMaterial.fromMap(Map<String, Object?> fields, {String? id}) {
    if (fields.length != 3 || fields['quantity'] is! num) {
      malformedDatabaseRecord();
    }
    final material = ProjectMaterial(
      name: databaseString(fields, 'name'),
      quantity: fields['quantity'] as num,
      unit: databaseString(fields, 'unit'),
      id: id,
    );
    if (!material.isValid) malformedDatabaseRecord();
    return material;
  }

  bool get isValid =>
      projectTextIsValid(name, 120) &&
      quantity.isFinite &&
      quantity > 0 &&
      quantity <= 1000000 &&
      projectTextIsValid(unit, 32);

  Map<String, Object?> toMap() => {
    'name': name,
    'quantity': quantity,
    'unit': unit,
  };
}

final class ProjectTool {
  const ProjectTool(this.name, {this.id});

  final String name;
  final String? id;

  factory ProjectTool.fromMap(Map<String, Object?> fields, {String? id}) {
    final tool = ProjectTool(databaseString(fields, 'name'), id: id);
    if (fields.length != 1 || !tool.isValid) malformedDatabaseRecord();
    return tool;
  }

  bool get isValid => projectTextIsValid(name, 120);

  Map<String, Object?> toMap() => {'name': name};
}

final class ProjectStep {
  const ProjectStep({
    required this.id,
    required this.title,
    required this.instruction,
    required this.isRequired,
    this.isChecked = false,
  });

  final String id;
  final String title;
  final String instruction;
  final bool isRequired;
  final bool isChecked;

  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  factory ProjectStep.fromMap(
    String id,
    Map<String, Object?> fields, {
    required bool isRequired,
    required bool isChecked,
  }) {
    final step = ProjectStep(
      id: id,
      title: databaseString(fields, 'title'),
      instruction: databaseString(fields, 'instruction'),
      isRequired: isRequired,
      isChecked: isChecked,
    );
    if (fields.length != 2 || !step.isValid) malformedDatabaseRecord();
    return step;
  }

  bool get isValid =>
      _idPattern.stringMatch(id) == id &&
      projectTextIsValid(title, 120) &&
      projectTextIsValid(instruction, 1200);

  ProjectStep withCheck(bool checked) => ProjectStep(
    id: id,
    title: title,
    instruction: instruction,
    isRequired: isRequired,
    isChecked: checked,
  );

  Map<String, Object?> toMap() => {'title': title, 'instruction': instruction};
}

final _blank = RegExp(r'^[\s\p{Z}\u000B\u0085\uFEFF]*$', unicode: true);

bool projectTextIsValid(String value, int maxLength) =>
    !_blank.hasMatch(value) && value.runes.length <= maxLength;

/// Bounded private content and checklist data committed with the parent revision.
final class ProjectStructure {
  ProjectStructure({
    required Iterable<ProjectMaterial> materials,
    required Iterable<ProjectTool> tools,
    required Iterable<ProjectStep> steps,
  }) : materials = List.unmodifiable(materials),
       tools = List.unmodifiable(tools),
       steps = List.unmodifiable(steps);

  static const maxEntries = 4;
  static const maxEntriesPerProject = 5;
  // Full replacement can touch each previous row and each new row in one
  // transaction, together with the project revision.
  static const maxVersionedEntries = 240;

  static final empty = ProjectStructure(materials: [], tools: [], steps: []);

  final List<ProjectMaterial> materials;
  final List<ProjectTool> tools;
  final List<ProjectStep> steps;

  int get entryCount => materials.length + tools.length + steps.length;
  bool get isEmpty => entryCount == 0;
  int get requiredCount => steps.where((step) => step.isRequired).length;
  int get checkedRequiredCount =>
      steps.where((step) => step.isRequired && step.isChecked).length;
  bool get hasChecks => steps.any((step) => step.isChecked);

  bool get fitsLegacyEnvelope =>
      entryCount <= maxEntriesPerProject &&
      materials.length <= maxEntries &&
      tools.length <= maxEntries &&
      steps.length <= maxEntries;

  bool get isValid =>
      entryCount <= maxVersionedEntries &&
      materials.every((item) => item.isValid) &&
      tools.every((item) => item.isValid) &&
      steps.every((item) => item.isValid) &&
      steps.map((step) => step.id).toSet().length == steps.length;

  factory ProjectStructure.fromMap(Map<String, Object?> fields) {
    final materials = fields['materials'];
    final tools = fields['tools'];
    final tutorial = fields['tutorial'];
    if (materials is! List<Object?> ||
        tools is! List<Object?> ||
        tutorial is! Map<String, Object?> ||
        materials.length > maxEntries ||
        tools.length > maxEntries ||
        tutorial.length != 4) {
      malformedDatabaseRecord();
    }
    final order = _ids(tutorial['order']);
    final requiredIds = _ids(tutorial['required']);
    final checkedIds = _ids(tutorial['checked']);
    final definitions = tutorial['steps'];
    if (materials.length + tools.length + order.length > maxEntriesPerProject ||
        definitions is! Map<String, Object?> ||
        definitions.length != order.length ||
        !order.toSet().containsAll(definitions.keys) ||
        !order.toSet().containsAll(requiredIds) ||
        !order.toSet().containsAll(checkedIds)) {
      malformedDatabaseRecord();
    }
    return ProjectStructure(
      materials: [
        for (final (index, item) in materials.indexed)
          ProjectMaterial.fromMap(_fields(item), id: 'legacy-$index'),
      ],
      tools: [
        for (final (index, item) in tools.indexed)
          ProjectTool.fromMap(_fields(item), id: 'legacy-$index'),
      ],
      steps: order.map(
        (id) => ProjectStep.fromMap(
          id,
          _fields(definitions[id]),
          isRequired: requiredIds.contains(id),
          isChecked: checkedIds.contains(id),
        ),
      ),
    );
  }

  factory ProjectStructure.fromVersioned(Map<String, Object?> fields) {
    List<Map<String, Object?>> rows(String key) {
      final value = fields[key];
      if (value is! List<Object?> || value.length > maxVersionedEntries) {
        malformedDatabaseRecord();
      }
      final rows = value.map(_fields).toList();
      final ids = rows.map((row) => databaseString(row, 'id')).toSet();
      if (ids.length != rows.length ||
          ids.any((id) => ProjectStep._idPattern.stringMatch(id) != id)) {
        malformedDatabaseRecord();
      }
      return rows;
    }

    Map<String, Object?> definition(
      Map<String, Object?> row,
      List<String> metadata,
    ) => Map.of(row)..removeWhere((key, _) => metadata.contains(key));

    final result = ProjectStructure(
      materials: rows('materials').map(
        (row) => ProjectMaterial.fromMap(
          definition(row, ['id']),
          id: databaseString(row, 'id'),
        ),
      ),
      tools: rows('tools').map(
        (row) => ProjectTool.fromMap(
          definition(row, ['id']),
          id: databaseString(row, 'id'),
        ),
      ),
      steps: rows('steps').map((row) {
        final required = row['isRequired'];
        final checked = row['isChecked'];
        if (required is! bool || checked is! bool) malformedDatabaseRecord();
        return ProjectStep.fromMap(
          databaseString(row, 'id'),
          definition(row, ['id', 'isRequired', 'isChecked']),
          isRequired: required,
          isChecked: checked,
        );
      }),
    );
    if (fields.length != 3 || !result.isValid) malformedDatabaseRecord();
    return result;
  }

  Map<String, Object?> toVersionedDraft() => {
    'materials': [
      for (final (index, item) in materials.indexed)
        {'id': item.id ?? 'draft-$index', ...item.toMap()},
    ],
    'tools': [
      for (final (index, item) in tools.indexed)
        {'id': item.id ?? 'draft-$index', ...item.toMap()},
    ],
    'steps': [
      for (final step in steps)
        {'id': step.id, ...step.toMap(), 'isRequired': step.isRequired},
    ],
  };

  ProjectStructure withStepCheck(String id, bool checked) {
    if (!steps.any((step) => step.id == id)) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    return ProjectStructure(
      materials: materials,
      tools: tools,
      steps: steps.map(
        (step) => step.id == id ? step.withCheck(checked) : step,
      ),
    );
  }

  Map<String, Object?> toMap() => {
    'materials': materials.map((item) => item.toMap()).toList(),
    'tools': tools.map((item) => item.toMap()).toList(),
    'tutorial': tutorialFields(),
  };

  Map<String, Object?> tutorialFields() => {
    'order': [for (final step in steps) step.id],
    'steps': {for (final step in steps) step.id: step.toMap()},
    'required': [
      for (final step in steps)
        if (step.isRequired) step.id,
    ],
    'checked': [
      for (final step in steps)
        if (step.isChecked) step.id,
    ],
  };

  static Map<String, Object?> _fields(Object? raw) =>
      raw is Map<String, Object?> ? raw : malformedDatabaseRecord();

  static List<String> _ids(Object? raw) {
    if (raw is! List<Object?> ||
        raw.length > maxEntries ||
        raw.any((value) => value is! String) ||
        raw.toSet().length != raw.length) {
      malformedDatabaseRecord();
    }
    return raw.cast<String>();
  }
}
