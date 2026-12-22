/// Formats [amount] as a price, such as `$12.50`.
String formatPrice(double amount) => '\$${amount.toStringAsFixed(2)}';
