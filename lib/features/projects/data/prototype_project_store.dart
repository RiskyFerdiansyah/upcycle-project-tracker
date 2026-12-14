import 'package:flutter/material.dart';

import '../../../models/project.dart';

const _sampleProjects = <Project>[
  Project(
    id: 'tin-can-planter',
    title: 'Tin Can Planter',
    description: 'Turn a clean tin can into a cheerful home for small plants.',
    category: 'Garden',
    materials: ['Tin can', 'Potting mix', 'Small plant'],
    tools: ['Scissors', 'Paintbrush'],
    steps: [
      'Wash and dry the can, then remove its label.',
      'Ask an adult to make a few drainage holes in the base.',
      'Decorate the outside with paint or paper and let it dry.',
      'Add potting mix and a small plant.',
    ],
    difficulty: 'Easy',
    estimatedTime: '30 min',
    icon: Icons.local_florist_rounded,
    iconBackground: Color(0xFFE3F0E1),
    status: ProjectStatus.completed,
  ),
  Project(
    id: 'tshirt-tote-bag',
    title: 'T-shirt Tote Bag',
    description: 'Give an old T-shirt a second life as a reusable tote.',
    category: 'Fashion',
    materials: ['Old T-shirt', 'Scissors'],
    tools: ['Fabric marker', 'Ruler'],
    steps: [
      'Lay the T-shirt flat and smooth out the fabric.',
      'Cut off both sleeves and trim a wider opening at the neckline.',
      'Cut short strips along the bottom edge of the shirt.',
      'Tie matching front and back strips together to close the bag.',
    ],
    difficulty: 'Easy',
    estimatedTime: '20 min',
    icon: Icons.shopping_bag_outlined,
    iconBackground: Color(0xFFFCEBD9),
    status: ProjectStatus.inProgress,
  ),
  Project(
    id: 'cardboard-organizer',
    title: 'Cardboard Organizer',
    description: 'Make a tidy desk organiser from a sturdy cardboard box.',
    category: 'Storage',
    materials: ['Cardboard', 'Paper wrap', 'Glue'],
    tools: ['Scissors', 'Ruler', 'Pencil'],
    steps: [
      'Measure and trim the box to the height you want.',
      'Cut cardboard dividers to fit inside the box.',
      'Cover the outside and dividers with reused paper.',
      'Glue the dividers in place and leave the organiser to dry.',
    ],
    difficulty: 'Easy',
    estimatedTime: '45 min',
    icon: Icons.inventory_2_outlined,
    iconBackground: Color(0xFFECE7D9),
    status: ProjectStatus.notStarted,
  ),
  Project(
    id: 'glass-jar-lantern',
    title: 'Glass Jar Lantern',
    description: 'Decorate a spare jar to make a soft light for your room.',
    category: 'Decor',
    materials: ['Glass jar', 'Twine', 'LED candle'],
    tools: ['Scissors', 'Craft glue'],
    steps: [
      'Wash the jar and remove any labels.',
      'Wrap twine around the jar and secure the ends with craft glue.',
      'Let the glue dry completely.',
      'Place an LED candle inside the jar.',
    ],
    difficulty: 'Medium',
    estimatedTime: '40 min',
    icon: Icons.light_mode_outlined,
    iconBackground: Color(0xFFFFF1CF),
  ),
  Project(
    id: 'bottle-watering-spike',
    title: 'Bottle Watering Spike',
    description: 'Reuse a plastic bottle to help water a small potted plant.',
    category: 'Garden',
    materials: ['Plastic bottle', 'Cotton cord', 'Potting mix'],
    tools: ['Scissors', 'Awl'],
    steps: [
      'Clean the bottle and remove its label.',
      'Ask an adult to make a small hole in the bottle cap.',
      'Thread cotton cord through the cap and fill the bottle with water.',
      'Place the bottle near a potted plant so the cord can feed water slowly.',
    ],
    difficulty: 'Easy',
    estimatedTime: '25 min',
    icon: Icons.water_drop_outlined,
    iconBackground: Color(0xFFDDEEF1),
  ),
];

/// In-memory project data for the current prototype session.
class PrototypeProjectStore extends ChangeNotifier {
  PrototypeProjectStore({bool includePrivateSamples = true})
    : _myProjects = includePrivateSamples
          ? _sampleProjects.take(3).toList()
          : [];

  final _gallery = List<Project>.of(_sampleProjects);
  final List<Project> _myProjects;
  final _personalProjects = <Project>[];
  final _contributions = <Project>[];

  List<Project> get gallery => List.unmodifiable(_gallery);
  List<Project> get myProjects => List.unmodifiable(_myProjects);
  List<Project> get contributions => List.unmodifiable(_contributions);

  Project? findById(String id) {
    for (final projects in [_myProjects, _gallery, _personalProjects]) {
      final project = projects.where((item) => item.id == id).firstOrNull;
      if (project != null) return project;
    }
    return null;
  }

  void addCommunityProject(Project project) {
    _save(_gallery, project);
    _save(_myProjects, project);
    _save(_contributions, project);
    notifyListeners();
  }

  void addRecreationDraft(Project project) {
    _save(_personalProjects, project);
    _save(_myProjects, project);
    notifyListeners();
  }

  void updateExistingProject(Project project) {
    for (final projects in [
      _gallery,
      _myProjects,
      _personalProjects,
      _contributions,
    ]) {
      _updateIfPresent(projects, project);
    }
    notifyListeners();
  }

  void updateProjectStatus(Project project, String status) {
    if (status != ProjectStatus.notStarted &&
        status != ProjectStatus.inProgress) {
      return;
    }
    final updated = project.withStatus(status);
    _save(_myProjects, updated);
    for (final projects in [_gallery, _personalProjects, _contributions]) {
      _updateIfPresent(projects, updated);
    }
    notifyListeners();
  }

  void _save(List<Project> projects, Project project) {
    if (!_updateIfPresent(projects, project)) {
      projects.insert(0, project);
    }
  }

  bool _updateIfPresent(List<Project> projects, Project project) {
    final index = projects.indexWhere((item) => item.id == project.id);
    if (index < 0) return false;
    projects[index] = project;
    return true;
  }
}
