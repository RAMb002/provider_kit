import 'package:change_notifier_kit_example/data/models.dart';
import 'package:material_ui/material_ui.dart';

/// A list of stores with their distance.
class StoreListView extends StatelessWidget {
  const StoreListView(this.stores, {super.key});

  final List<Store> stores;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final Store store in stores)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.storefront_outlined)),
            title: Text(store.name),
            subtitle: Text(store.address),
            trailing: Text('${store.distanceKm.toStringAsFixed(1)} km'),
          ),
      ],
    );
  }
}
