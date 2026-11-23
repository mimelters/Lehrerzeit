import 'package:material_ui/material_ui.dart';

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
  };
  return map[name] ?? Icons.label;
}
