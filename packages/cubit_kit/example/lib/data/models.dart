/// A product of the shop.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.rating,
    this.isFavorite = false,
  });

  final int id;
  final String name;
  final Category category;
  final double price;
  final double rating;
  final bool isFavorite;

  Product copyWith({bool? isFavorite}) {
    return Product(
      id: id,
      name: name,
      category: category,
      price: price,
      rating: rating,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  @override
  String toString() => isFavorite ? '$name ♥' : name;
}

/// The categories of the shop.
enum Category {
  audio('Audio'),
  home('Home'),
  kitchen('Kitchen'),
  outdoors('Outdoors'),
  wearables('Wearables');

  const Category(this.label);

  final String label;
}

/// The steps of an order, in order.
enum OrderStatus {
  placed('Order placed'),
  packed('Packed'),
  shipped('Shipped'),
  outForDelivery('Out for delivery'),
  delivered('Delivered');

  const OrderStatus(this.label);

  final String label;
}

/// A review written for a product.
class Review {
  const Review({
    required this.productId,
    required this.rating,
    required this.comment,
  });

  final int productId;
  final int rating;
  final String comment;
}

/// How an order reaches the customer.
enum DeliveryOption {
  standard('Standard', 'Arrives in 3–5 days', 0),
  express('Express', 'Arrives tomorrow', 9.99),
  pickup('Store pickup', 'Ready in 2 hours', 0);

  const DeliveryOption(this.label, this.estimate, this.fee);

  final String label;
  final String estimate;
  final double fee;
}

/// An item of the shopping list.
class ShoppingItem {
  const ShoppingItem({required this.id, required this.name});

  final int id;
  final String name;

  @override
  String toString() => name;
}

/// A message of the support chat.
class ChatMessage {
  const ChatMessage(this.text, {required this.isMine});

  final String text;

  /// Whether the customer wrote it, and not the shop.
  final bool isMine;

  @override
  String toString() => text;
}
