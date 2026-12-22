import 'package:change_notifier_kit_example/data/catalog.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/network_simulator.dart';
import 'package:change_notifier_kit_example/data/shop_exceptions.dart';

/// A fake shop backend that answers after a short delay, under the
/// conditions of its [network].
class ShopApi {
  ShopApi(this.network);

  final NetworkSimulator network;

  final Set<int> _favorites = {};

  /// Returns up to [limit] products after [offset], whose names contain
  /// [query], from [category] when given.
  Future<List<Product>> fetchProducts({
    String query = '',
    Category? category,
    int offset = 0,
    int limit = 20,
  }) async {
    await _request();
    if (network.returnNoResults.state) return [];

    final String search = query.trim().toLowerCase();
    return catalog
        .where((product) => category == null || product.category == category)
        .where((product) => product.name.toLowerCase().contains(search))
        .skip(offset)
        .take(limit)
        .map(
          (product) =>
              product.copyWith(isFavorite: _favorites.contains(product.id)),
        )
        .toList();
  }

  /// Returns the best rated products.
  Future<List<Product>> fetchTopPicks() async {
    await _request();
    if (network.returnNoResults.state) return [];

    final List<Product> products = [...catalog]
      ..sort((a, b) => b.rating.compareTo(a.rating));
    return products.take(8).toList();
  }

  /// Saves whether the product [id] is a favorite.
  Future<void> setFavorite(int id, {required bool isFavorite}) async {
    await _request();

    if (isFavorite) {
      _favorites.add(id);
    } else {
      _favorites.remove(id);
    }
  }

  /// Posts a review.
  Future<void> submitReview(Review review) => _request();

  /// Returns the stores near [postcode].
  Future<List<Store>> findStores(String postcode) async {
    await _request();
    final String code = postcode.trim().toUpperCase();
    if (network.returnNoResults.state || code.isEmpty) return [];

    return [
      Store(
        name: 'Market Street',
        address: '12 Market Street, $code',
        distanceKm: 0.8,
      ),
      Store(
        name: 'Riverside',
        address: '4 Riverside Walk, $code',
        distanceKm: 2.3,
      ),
      Store(
        name: 'Old Town',
        address: '87 High Street, $code',
        distanceKm: 4.1,
      ),
    ];
  }

  /// Follows an order from placed to delivered.
  Stream<OrderStatus> trackOrder() async* {
    await _request();

    for (final OrderStatus status in OrderStatus.values) {
      yield status;
      if (status != OrderStatus.delivered) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  Future<void> _request() async {
    await Future<void>.delayed(
      network.isSlow.state
          ? const Duration(seconds: 3)
          : const Duration(milliseconds: 600),
    );

    if (!network.isOnline.state) throw const OfflineException();

    if (network.failNextRequest.state) {
      network.failNextRequest.state = false;
      throw const ServerException();
    }
  }
}
