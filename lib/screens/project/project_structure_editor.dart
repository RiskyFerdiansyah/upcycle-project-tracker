import 'package:flutter/material.dart';

import '../../features/projects/domain/project_repository.dart';
import '../../features/projects/domain/project_structure.dart';
import '../../theme/app_tokens.dart';

class ProjectStructureEditor extends StatelessWidget {
  const ProjectStructureEditor({
    required this.content,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final ProjectStructure content;
  final ValueChanged<ProjectStructure> onChanged;
  final bool enabled;

  void _change({
    List<ProjectMaterial>? materials,
    List<ProjectTool>? tools,
    List<ProjectStep>? steps,
  }) => onChanged(
    ProjectStructure(
      materials: materials ?? content.materials,
      tools: tools ?? content.tools,
      steps: steps ?? content.steps,
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (content.entryCount >= ProjectStructure.maxVersionedEntries)
        Text(
          'This project has reached its ${ProjectStructure.maxVersionedEntries}-entry limit. '
          'Remove an entry to add another.',
        ),
      _StructureSection<ProjectMaterial>(
        name: 'Materials',
        itemName: 'material',
        items: content.materials,
        titleOf: (item) => item.name,
        detailOf: (item) => '${item.quantity} ${item.unit}',
        enabled: enabled,
        hasRoom: content.entryCount < ProjectStructure.maxVersionedEntries,
        onChanged: (items) => _change(materials: items),
        edit: (item) => _editMaterial(context, item),
      ),
      _StructureSection<ProjectTool>(
        name: 'Tools',
        itemName: 'tool',
        items: content.tools,
        titleOf: (item) => item.name,
        enabled: enabled,
        hasRoom: content.entryCount < ProjectStructure.maxVersionedEntries,
        onChanged: (items) => _change(tools: items),
        edit: (item) => _editTool(context, item),
      ),
      _StructureSection<ProjectStep>(
        name: 'Tutorial steps',
        itemName: 'step',
        items: content.steps,
        titleOf: (step) => step.title,
        detailOf: (step) => step.isRequired ? 'Required' : 'Optional',
        enabled: enabled,
        hasRoom: content.entryCount < ProjectStructure.maxVersionedEntries,
        ordered: true,
        onChanged: (items) => _change(steps: items),
        edit: (step) => _editStep(context, step),
      ),
    ],
  );
}

class _StructureSection<T> extends StatefulWidget {
  const _StructureSection({
    required this.name,
    required this.itemName,
    required this.items,
    required this.titleOf,
    this.detailOf,
    required this.enabled,
    required this.hasRoom,
    this.ordered = false,
    required this.onChanged,
    required this.edit,
  });

  final String name;
  final String itemName;
  final List<T> items;
  final String Function(T) titleOf;
  final String Function(T)? detailOf;
  final bool enabled;
  final bool hasRoom;
  final bool ordered;
  final ValueChanged<List<T>> onChanged;
  final Future<T?> Function(T?) edit;

  @override
  State<_StructureSection<T>> createState() => _StructureSectionState<T>();
}

class _StructureSectionState<T> extends State<_StructureSection<T>> {
  final _expansion = ExpansibleController();

  @override
  void dispose() {
    _expansion.dispose();
    super.dispose();
  }

  Future<void> _edit(BuildContext context, [int? index]) async {
    final result = await widget.edit(
      index == null ? null : widget.items[index],
    );
    if (result == null || !context.mounted) return;
    final updated = widget.items.toList();
    if (index == null) {
      updated.add(result);
    } else {
      updated[index] = result;
    }
    widget.onChanged(updated);
    if (index == null) _expansion.expand();
  }

  Future<void> _remove(BuildContext context, int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Remove ${widget.itemName}?'),
        content: Text(
          'Remove “${widget.titleOf(widget.items[index])}” from this draft?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      widget.onChanged(widget.items.toList()..removeAt(index));
    }
  }

  void _move(int index, int destination) {
    final updated = widget.items.toList();
    final item = updated.removeAt(index);
    updated.insert(destination, item);
    widget.onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final name = widget.name;
    final enabled = widget.enabled;
    final ordered = widget.ordered;
    final titleOf = widget.titleOf;
    final count = items.length;
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExpansionTile(
            controller: _expansion,
            title: Text(name),
            subtitle: Text(
              count == 0
                  ? 'None added'
                  : '$count ${widget.itemName}${count == 1 ? '' : 's'}',
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            childrenPadding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            children: [
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text('No ${name.toLowerCase()} yet.'),
                ),
              for (final (index, item) in items.indexed)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          ordered
                              ? '${index + 1}. ${titleOf(item)}'
                              : titleOf(item),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (widget.detailOf case final details?)
                          Text(details(item)),
                        Wrap(
                          children: [
                            if (ordered) ...[
                              IconButton(
                                tooltip: 'Move ${titleOf(item)} up',
                                onPressed: enabled && index > 0
                                    ? () => _move(index, index - 1)
                                    : null,
                                icon: const Icon(Icons.arrow_upward_rounded),
                              ),
                              IconButton(
                                tooltip: 'Move ${titleOf(item)} down',
                                onPressed: enabled && index + 1 < items.length
                                    ? () => _move(index, index + 1)
                                    : null,
                                icon: const Icon(Icons.arrow_downward_rounded),
                              ),
                            ],
                            IconButton(
                              tooltip: 'Edit ${titleOf(item)}',
                              onPressed: enabled
                                  ? () => _edit(context, index)
                                  : null,
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Remove ${titleOf(item)}',
                              onPressed: enabled
                                  ? () => _remove(context, index)
                                  : null,
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: TextButton.icon(
              onPressed: enabled && widget.hasRoom
                  ? () => _edit(context)
                  : null,
              icon: const Icon(Icons.add_rounded),
              label: Text('Add ${widget.itemName}'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<ProjectMaterial?> _editMaterial(
  BuildContext context,
  ProjectMaterial? item,
) => _editEntry(
  context,
  title: item == null ? 'Add material' : 'Edit material',
  fields: [
    _EntryField('Material name', item?.name ?? '', 120),
    _EntryField(
      'Quantity',
      item?.quantity.toString() ?? '1',
      16,
      numeric: true,
    ),
    _EntryField('Unit', item?.unit ?? 'pieces', 32, unit: true),
  ],
  build: (values, _) => ProjectMaterial(
    name: values[0],
    quantity: num.parse(values[1]),
    unit: values[2],
    id: item?.id ?? newProjectRequestId(),
  ),
);

Future<ProjectTool?> _editTool(BuildContext context, ProjectTool? item) =>
    _editEntry(
      context,
      title: item == null ? 'Add tool' : 'Edit tool',
      fields: [_EntryField('Tool name', item?.name ?? '', 120)],
      build: (values, _) =>
          ProjectTool(values[0], id: item?.id ?? newProjectRequestId()),
    );

Future<ProjectStep?> _editStep(BuildContext context, ProjectStep? item) =>
    _editEntry(
      context,
      title: item == null ? 'Add tutorial step' : 'Edit tutorial step',
      fields: [
        _EntryField('Step title', item?.title ?? '', 120),
        _EntryField(
          'Instructions',
          item?.instruction ?? '',
          1200,
          multiline: true,
        ),
      ],
      requiredStep: item?.isRequired ?? true,
      build: (values, requiredStep) => ProjectStep(
        id: item?.id ?? newProjectRequestId(),
        title: values[0],
        instruction: values[1],
        isRequired: requiredStep!,
        isChecked:
            item != null &&
            item.isChecked &&
            item.title == values[0] &&
            item.instruction == values[1] &&
            item.isRequired == requiredStep,
      ),
    );

class _EntryField {
  const _EntryField(
    this.label,
    this.initialValue,
    this.limit, {
    this.numeric = false,
    this.multiline = false,
    this.unit = false,
  });

  final String label;
  final String initialValue;
  final int limit;
  final bool numeric;
  final bool multiline;
  final bool unit;

  String? validate(String? input) {
    final value = input?.trim() ?? '';
    if (numeric) {
      final number = num.tryParse(value);
      return number != null &&
              number.isFinite &&
              number > 0 &&
              number <= 1000000
          ? null
          : 'Enter a quantity above 0 and at most 1,000,000.';
    }
    if (value.runes.length > limit) return 'Use at most $limit characters.';
    return projectTextIsValid(value, limit)
        ? null
        : 'Enter ${label.toLowerCase()}.';
  }
}

Future<T?> _editEntry<T>(
  BuildContext context, {
  required String title,
  required List<_EntryField> fields,
  required T Function(List<String>, bool?) build,
  bool? requiredStep,
}) async {
  final form = GlobalKey<FormState>();
  final values = fields.map((field) => field.initialValue).toList();
  var checked = requiredStep;
  const commonUnits = [
    'pieces',
    'sheets',
    'sets',
    'rolls',
    'g',
    'kg',
    'mL',
    'L',
    'cm',
    'm',
  ];
  final unitField = fields.where((field) => field.unit).firstOrNull;
  var selectedUnit =
      unitField == null || commonUnits.contains(unitField.initialValue)
      ? unitField?.initialValue
      : '';
  return showDialog<T>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.md,
            children: [
              for (final (index, field) in fields.indexed)
                if (field.unit) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selectedUnit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Custom unit'),
                      ),
                      for (final unit in commonUnits)
                        DropdownMenuItem(value: unit, child: Text(unit)),
                    ],
                    onChanged: (value) => setState(() => selectedUnit = value),
                    onSaved: (value) {
                      if (value?.isNotEmpty ?? false) values[index] = value!;
                    },
                  ),
                  if (selectedUnit == '')
                    TextFormField(
                      initialValue: commonUnits.contains(field.initialValue)
                          ? ''
                          : field.initialValue,
                      decoration: const InputDecoration(
                        labelText: 'Custom unit',
                      ),
                      validator: field.validate,
                      onSaved: (value) => values[index] = value!.trim(),
                    ),
                ] else
                  TextFormField(
                    initialValue: field.initialValue,
                    decoration: InputDecoration(labelText: field.label),
                    keyboardType: field.numeric
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : field.multiline
                        ? TextInputType.multiline
                        : TextInputType.text,
                    minLines: field.multiline ? 2 : 1,
                    maxLines: field.multiline ? 4 : 1,
                    validator: field.validate,
                    onSaved: (value) => values[index] = value!.trim(),
                  ),
              if (checked != null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Required for completion'),
                  value: checked,
                  onChanged: (value) => setState(() => checked = value),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              Navigator.pop(dialog, build(values, checked));
            },
            child: const Text('Save entry'),
          ),
        ],
      ),
    ),
  );
}
