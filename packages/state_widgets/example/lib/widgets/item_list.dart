import 'package:material_ui/material_ui.dart';

class ItemList extends StatelessWidget {
  const ItemList(this.items, {super.key});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [for (final String item in items) ListTile(title: Text(item))],
    );
  }
}
