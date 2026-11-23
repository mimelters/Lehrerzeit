import 'package:material_ui/material_ui.dart';

/// Icons offered in the category editor, in display order.
const categoryIconChoices = <String>[
  'school',
  'menu_book',
  'edit_note',
  'groups',
  'people',
  'family_restroom',
  'folder',
  'auto_stories',
  'diversity_3',
  'label',
  'computer',
  'event',
  'phone',
  'mail',
  'science',
  'sports_soccer',
  'palette',
  'music_note',
];

/// Colors offered in the category editor, in display order.
const categoryColorChoices = <int>[
  0xFF1565C0, // blue
  0xFF0277BD, // light blue
  0xFF00695C, // teal
  0xFF2E7D32, // green
  0xFF558B2F, // light green
  0xFFE65100, // orange
  0xFFBF360C, // deep orange
  0xFF6A1B9A, // purple
  0xFFAD1457, // pink
  0xFF4E342E, // brown
  0xFF6D4C41, // light brown
  0xFF546E7A, // blue grey
];

IconData categoryIconData(String name) {
  const map = <String, IconData>{
    'school': Icons.school,
    'menu_book': Icons.menu_book,
    'edit_note': Icons.edit_note,
    'groups': Icons.groups,
    'people': Icons.people,
    'family_restroom': Icons.family_restroom,
    'folder': Icons.folder,
    'auto_stories': Icons.auto_stories,
    'diversity_3': Icons.diversity_3,
    'label': Icons.label,
    'computer': Icons.computer,
    'event': Icons.event,
    'phone': Icons.phone,
    'mail': Icons.mail,
    'science': Icons.science,
    'sports_soccer': Icons.sports_soccer,
    'palette': Icons.palette,
    'music_note': Icons.music_note,
  };
  return map[name] ?? Icons.label;
}

