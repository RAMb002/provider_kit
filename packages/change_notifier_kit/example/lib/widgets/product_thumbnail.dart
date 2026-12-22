import 'package:change_notifier_kit_example/data/models.dart';
import 'package:material_ui/material_ui.dart';

/// A rounded square with the icon of a product's category.
class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail(this.category, {super.key});

  final Category category;

  static const Map<Category, (IconData, Color)> _styles = {
    Category.audio: (Icons.headphones_rounded, Color(0xFF5C6BC0)),
    Category.home: (Icons.chair_outlined, Color(0xFF8D6E63)),
    Category.kitchen: (Icons.coffee_maker_outlined, Color(0xFFEF6C00)),
    Category.outdoors: (Icons.landscape_outlined, Color(0xFF2E7D32)),
    Category.wearables: (Icons.watch_outlined, Color(0xFF00838F)),
  };

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color) = _styles[category]!;

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color),
    );
  }
}
