import 'dart:typed_data';

import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';

const categories = ['Garden', 'Fashion', 'Storage', 'Decor', 'Other'];
const difficulties = ['Easy', 'Medium', 'Hard'];

enum PhotoSlot { thumbnail, cover, result }

typedef PhotoKey = ({String publicationId, int version, PhotoSlot slot});
typedef PublicationSource = ({String projectId, int revision});
typedef PublicationSelection = ({String category, String difficulty});
typedef PublicationStatus = ({String status, int revision, int version});

final class Publication {
  Publication.fromMap(this.id, Map<String, Object?> fields)
    : title = databaseString(fields, 'title'),
      creatorName = databaseString(fields, 'creatorDisplayName'),
      creatorId = databaseString(fields, 'creatorId'),
      category = databaseString(fields, 'categoryId'),
      difficulty = databaseString(fields, 'difficulty'),
      version = _positive(fields['version']),
      stepCount = _positive(fields['stepCount']) {
    if (fields['status'] != 'published' ||
        fields['schemaVersion'] != 1 ||
        fields['origin'] != 'original' ||
        fields['synthetic'] != true ||
        !categories.contains(category) ||
        !difficulties.contains(difficulty) ||
        stepCount > 239) {
      malformedDatabaseRecord();
    }
  }

  final String id, title, creatorName, creatorId, category, difficulty;
  final int version, stepCount;

  PhotoKey photo(PhotoSlot slot) =>
      (publicationId: id, version: version, slot: slot);
}

int _positive(Object? value) =>
    value is int && value > 0 ? value : malformedDatabaseRecord();

typedef MaterialItem = ({String name, num quantity, String unit});
typedef TutorialItem = ({String title, String instruction, bool required});

final class PublishedTutorial {
  PublishedTutorial._(
    this.project,
    this.description,
    this.materials,
    this.tools,
    this.steps,
  );

  factory PublishedTutorial.fromMap(
    Publication project,
    Map<String, Object?> fields,
  ) {
    final rows = fields['rows'];
    if (rows is! List<Object?> || rows.length > 240) malformedDatabaseRecord();
    final materials = <MaterialItem>[];
    final tools = <String>[];
    final steps = <TutorialItem>[];
    for (final row in rows) {
      if (row is! Map<String, Object?>) malformedDatabaseRecord();
      switch (row['kind']) {
        case 'material':
          final quantity = row['quantity'];
          if (quantity is! num || !quantity.isFinite || quantity <= 0) {
            malformedDatabaseRecord();
          }
          materials.add((
            name: databaseString(row, 'name'),
            quantity: quantity,
            unit: databaseString(row, 'unit'),
          ));
        case 'tool':
          tools.add(databaseString(row, 'name'));
        case 'step':
          final required = row['isRequired'];
          if (required is! bool) malformedDatabaseRecord();
          steps.add((
            title: databaseString(row, 'title'),
            instruction: databaseString(row, 'instruction'),
            required: required,
          ));
        default:
          malformedDatabaseRecord();
      }
    }
    if (materials.isEmpty ||
        steps.length != project.stepCount ||
        !steps.any((s) => s.required)) {
      malformedDatabaseRecord();
    }
    return PublishedTutorial._(
      project,
      databaseString(fields, 'description'),
      List.unmodifiable(materials),
      List.unmodifiable(tools),
      List.unmodifiable(steps),
    );
  }

  final Publication project;
  final String description;
  final List<MaterialItem> materials;
  final List<String> tools;
  final List<TutorialItem> steps;
}

typedef PublicationPreview = ({
  PublishedTutorial tutorial,
  Uint8List cover,
  Uint8List result,
  String digest,
  int revision,
  PublicationSelection selection,
});

typedef DiscoveryQuery = ({
  String prefix,
  String? category,
  String? difficulty,
  bool alphabetical,
});
const recentProjects = (
  prefix: '',
  category: null,
  difficulty: null,
  alphabetical: false,
);

abstract interface class RemakeRepository {
  Future<String> recreate(Publication publication);
}

abstract interface class PublicationRepository {
  Future<DatabasePage<Publication>> page({
    DiscoveryQuery query = recentProjects,
    DatabaseCursor? after,
  });
  Future<PublishedTutorial?> detail(String id);
  Future<Uint8List> photo(PhotoKey photo);
  Future<PublicationStatus> status(PublicationSource source);
  Future<PublicationPreview> preview(
    PublicationSource source,
    PublicationSelection selection,
  );
  Future<PublicationStatus> publish(
    PublicationSource source,
    PublicationPreview preview,
    String requestId,
  );
  Future<PublicationStatus> archive(
    PublicationSource source,
    int revision,
    String requestId,
  );
}
