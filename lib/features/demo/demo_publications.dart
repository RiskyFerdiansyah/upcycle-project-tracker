import 'package:flutter/services.dart';

import '../../core/database/database_types.dart';
import '../community/domain/publication.dart';

/// Static public subset of tool/publication_fixtures.mjs. No fixture grants,
/// private documents, upload tickets, or network adapter are involved.
final class DemoPublications implements PublicationRepository {
  static final _catalog = {
    for (final tutorial in [
      _tutorial(
        'garden',
        'Tin can succulent garden',
        'Aina Noor',
        'Garden',
        'Easy',
        'Give three empty tins a second life on a sunny windowsill. A coat of paint brings the little garden together.',
        [
          ('Clean tins', 3, 'pieces'),
          ('Paint', 1, 'pot'),
          ('Potted succulents', 3, 'plants'),
        ],
        ['Paintbrush'],
        [
          (
            'Prepare the tins',
            'Wash and dry the tins. Use only smooth, finished rims.',
          ),
          (
            'Add the plants',
            'Paint the outside, let it dry and nest a potted succulent inside each tin.',
          ),
        ],
      ),
      _tutorial(
        'tote',
        'Denim market tote',
        'Mei Lim',
        'Fashion',
        'Medium',
        'Keep a favourite jeans pocket in reach on a patchwork carryall.',
        [
          ('Old jeans', 1, 'pair'),
          ('Webbing handles', 2, 'pieces'),
          ('Thread', 1, 'spool'),
        ],
        ['Sewing machine', 'Fabric scissors'],
        [
          (
            'Piece the fabric',
            'Cut two matching panels from the jeans. Lay out the denim pieces with the pocket facing out and join them.',
          ),
          (
            'Finish the bag',
            'Stitch the sides and base, fold the rim and attach the two handles.',
          ),
        ],
      ),
      _tutorial(
        'organiser',
        'Cardboard desk organiser',
        'Ravi Tan',
        'Storage',
        'Easy',
        'Bring order to loose stationery with a tiered caddy made from packaging.',
        [
          ('Cardboard boxes', 3, 'pieces'),
          ('Kraft paper', 1, 'sheet'),
          ('Glue', 1, 'tube'),
        ],
        ['Ruler', 'Scissors'],
        [
          (
            'Arrange the boxes',
            'Line up the smallest box at the front and the tallest behind it.',
          ),
          (
            'Join the tiers',
            'Cover each box with kraft paper. Glue the sides together and allow to dry.',
          ),
        ],
      ),
    ])
      tutorial.project.id: tutorial,
  };

  static PublishedTutorial _tutorial(
    String id,
    String title,
    String creator,
    String category,
    String difficulty,
    String description,
    List<(String, int, String)> materials,
    List<String> tools,
    List<(String, String)> steps,
  ) => PublishedTutorial.fromMap(
    Publication.fromMap(id, {
      'title': title,
      'creatorDisplayName': creator,
      'creatorId': 'sample-$id',
      'categoryId': category,
      'difficulty': difficulty,
      'version': 1,
      'stepCount': steps.length,
      'schemaVersion': 1,
      'origin': 'original',
      'status': 'published',
      'synthetic': true,
    }),
    {
      'description': description,
      'rows': [
        for (final (name, quantity, unit) in materials)
          {
            'kind': 'material',
            'name': name,
            'quantity': quantity,
            'unit': unit,
          },
        for (final tool in tools) {'kind': 'tool', 'name': tool},
        for (final (heading, instruction) in steps)
          {
            'kind': 'step',
            'title': heading,
            'instruction': instruction,
            'isRequired': true,
          },
      ],
    },
  );

  @override
  Future<DatabasePage<Publication>> page({
    DiscoveryQuery query = recentProjects,
    DatabaseCursor? after,
  }) async {
    final prefix = query.prefix.trim().toLowerCase();
    final cards = _catalog.values
        .map((item) => item.project)
        .where(
          (p) =>
              after == null &&
              (query.category == null || query.category == p.category) &&
              (query.difficulty == null || query.difficulty == p.difficulty) &&
              p.title.toLowerCase().startsWith(prefix),
        )
        .toList();
    if (query.alphabetical || prefix.isNotEmpty) {
      cards.sort((a, b) => a.title.compareTo(b.title));
    }
    return DatabasePage(
      records: cards,
      metadata: const DatabaseMetadata(
        isFromCache: false,
        hasPendingWrites: false,
      ),
    );
  }

  @override
  Future<PublishedTutorial?> detail(String id) async => _catalog[id];

  @override
  Future<Uint8List> photo(PhotoKey photo) async {
    final tutorial = _catalog[photo.publicationId];
    if (tutorial == null || tutorial.project.version != photo.version) {
      throw const DatabaseFailure(DatabaseIssue.notFound);
    }
    final slot = photo.slot == PhotoSlot.result ? 'result' : 'cover';
    final bytes = await rootBundle.load(
      'assets/images/demo/${tutorial.project.id}-$slot.jpg',
    );
    return Uint8List.sublistView(bytes);
  }

  Never _disabled() =>
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
  @override
  Future<PublicationStatus> status(PublicationSource source) async =>
      _disabled();
  @override
  Future<PublicationPreview> preview(
    PublicationSource source,
    PublicationSelection selection,
  ) async => _disabled();
  @override
  Future<PublicationStatus> publish(
    PublicationSource source,
    PublicationPreview preview,
    String requestId,
  ) async => _disabled();
  @override
  Future<PublicationStatus> archive(
    PublicationSource source,
    int revision,
    String requestId,
  ) async => _disabled();
}
