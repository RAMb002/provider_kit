import 'package:change_notifier_kit_example/data/models.dart';

const Map<Category, List<String>> _names = {
  Category.audio: [
    'Studio Headphones',
    'Wireless Earbuds',
    'Bookshelf Speaker',
    'Portable Speaker',
    'Vinyl Turntable',
    'Soundbar',
    'USB Microphone',
    'Noise-Cancelling Headset',
    'Smart Speaker',
    'DAC Amplifier',
  ],
  Category.home: [
    'Linen Throw',
    'Desk Lamp',
    'Ceramic Vase',
    'Wall Clock',
    'Scented Candle',
    'Storage Basket',
    'Air Purifier',
    'Bamboo Shelf',
    'Floor Cushion',
    'Wool Rug',
  ],
  Category.kitchen: [
    'Pour-Over Kettle',
    'Chef Knife',
    'Cast Iron Skillet',
    'Espresso Grinder',
    'Stoneware Mugs',
    'Cutting Board',
    'Glass Teapot',
    'Stand Mixer',
    'Spice Rack',
    'Water Bottle',
  ],
  Category.outdoors: [
    'Trail Backpack',
    'Camping Stove',
    'Hammock',
    'Headlamp',
    'Rain Jacket',
    'Insulated Flask',
    'Trekking Poles',
    'Sleeping Bag',
    'Folding Chair',
    'Compass',
  ],
  Category.wearables: [
    'Fitness Band',
    'Smart Watch',
    'Running Cap',
    'Leather Strap',
    'Sport Sunglasses',
    'Heart Rate Monitor',
    'Smart Ring',
    'Wool Socks',
    'Travel Wallet',
    'Canvas Tote',
  ],
};

/// Every product of the shop, mixing the categories.
final List<Product> catalog = [
  for (int index = 0; index < 10; index++)
    for (final Category category in Category.values)
      Product(
        id: category.index * 100 + index,
        name: _names[category]![index],
        category: category,
        price: 12 + ((category.index * 7 + index * 13) % 40) * 4.5,
        rating: 3.6 + ((category.index + index * 3) % 14) / 10,
      ),
];

/// Two products from each category.
final List<Product> featuredProducts = [
  for (final Product product in catalog)
    if (product.id % 100 < 2) product,
];
