import 'package:material_ui/material_ui.dart';

import '../../core/category_icons.dart';
import '../../data/database.dart';

class CategoryPickerSheet extends StatelessWidget {
  final List<Category> categories;
  const CategoryPickerSheet({super.key, required this.categories});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.85,
      builder: (context, scroll) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Tätigkeit wählen',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: categories.length,
              itemBuilder: (context, i) {
                final cat = categories[i];
                final color = Color(cat.colorValue);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.15),
                    child: Icon(categoryIconData(cat.iconName),
                        color: color, size: 20),
                  ),
                  title: Text(cat.name),
                  onTap: () => Navigator.of(context).pop(cat),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
