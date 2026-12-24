import 'dart:async';

import 'package:cubit_kit_example/data/catalog.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:cubit_kit_example/data/shop_exceptions.dart';

/// A fake shop backend that answers after a short delay, under the
/// conditions of its [network].
class ShopApi {
  ShopApi(this.network);

  final NetworkCubit network;

  final Set<int> _favorites = {};

  final List<ShoppingItem> _shoppingList = [
    const ShoppingItem(id: 1, name: 'Oat milk'),
    const ShoppingItem(id: 2, name: 'Coffee beans'),
    const ShoppingItem(id: 3, name: 'Batteries'),
  ];
  int _lastItemId = 3;

  final StreamController<List<ChatMessage>> _chat =
      StreamController.broadcast();
  List<ChatMessage> _messages = const [
    ChatMessage('Hi! How can we help?', isMine: false),
  ];

  /// Returns up to [limit] products after [offset], whose names contain
  /// [query], from [category] when given.
  Future<List<Product>> fetchProducts({
    String query = '',
    Category? category,
    int offset = 0,
    int limit = 20,
  }) async {
    await _request();
    if (network.isOn(NetworkCondition.noResults)) return [];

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

  /// Returns the shopping list, in the order the items were added or
  /// [sortedByName].
  Future<List<ShoppingItem>> fetchShoppingList({
    required bool sortedByName,
  }) async {
    await _request();

    return [..._shoppingList]
      ..sort((a, b) => sortedByName ? a.name.compareTo(b.name) : a.id - b.id);
  }

  /// Adds an item to the shopping list.
  Future<void> addItem(String name) async {
    await _request();
    _shoppingList.add(ShoppingItem(id: ++_lastItemId, name: name));
  }

  /// Removes the item [id] from the shopping list.
  Future<void> removeItem(int id) async {
    await _request();
    _shoppingList.removeWhere((item) => item.id == id);
  }

  /// The messages of the support chat, now and after every new one.
  Stream<List<ChatMessage>> watchChat() async* {
    await _request();

    yield _messages;
    yield* _chat.stream;
  }

  /// Sends a message, which the shop answers a second later.
  Future<void> sendMessage(String text) async {
    await _request();

    _addMessage(ChatMessage(text, isMine: true));
    Timer(const Duration(seconds: 1), () {
      _addMessage(
        const ChatMessage('Thanks! We are looking into it.', isMine: false),
      );
    });
  }

  /// Ends the support chat.
  void dispose() => _chat.close();

  void _addMessage(ChatMessage message) {
    if (_chat.isClosed) return;

    _messages = [..._messages, message];
    _chat.add(_messages);
  }

  Future<void> _request() async {
    await Future<void>.delayed(
      network.isOn(NetworkCondition.slowNetwork)
          ? const Duration(seconds: 3)
          : const Duration(milliseconds: 600),
    );

    if (network.isOn(NetworkCondition.offline)) throw const OfflineException();

    if (network.isOn(NetworkCondition.failNextRequest)) {
      network.toggle(NetworkCondition.failNextRequest);
      throw const ServerException();
    }
  }
}
