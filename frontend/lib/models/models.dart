class User {
  final int id;
  final String phoneNumber;
  final String fullName;
  final String role;

  User({
    required this.id,
    required this.phoneNumber,
    required this.fullName,
    required this.role,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? 0,
      phoneNumber: json['phone_number'] ?? '',
      fullName: json['full_name'] ?? '',
      role: json['role'] ?? 'buyer',
    );
  }
}

class LiveStream {
  final int id;
  final int sellerId;
  final String title;
  final String streamKey;
  final String? playbackUrl;
  final bool isActive;
  final DateTime startedAt;
  final User? seller;

  LiveStream({
    required this.id,
    required this.sellerId,
    required this.title,
    required this.streamKey,
    this.playbackUrl,
    required this.isActive,
    required this.startedAt,
    this.seller,
  });

  factory LiveStream.fromJson(Map<String, dynamic> json) {
    return LiveStream(
      id: json['id'] ?? 0,
      sellerId: json['seller_id'] ?? 0,
      title: json['title'] ?? '',
      streamKey: json['stream_key'] ?? '',
      playbackUrl: json['playback_url'],
      isActive: json['is_active'] ?? false,
      startedAt: DateTime.parse(json['started_at'] ?? DateTime.now().toIso8601String()),
      seller: json['seller'] != null ? User.fromJson(json['seller']) : null,
    );
  }
}

class Product {
  final int id;
  final int liveId;
  final String name;
  final String? description;
  final int price;
  final int stock;
  final String? imageUrl;
  final bool isPinned;

  Product({
    required this.id,
    required this.liveId,
    required this.name,
    this.description,
    required this.price,
    required this.stock,
    this.imageUrl,
    required this.isPinned,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? 0,
      liveId: json['live_id'] ?? 0,
      name: json['name'] ?? '',
      description: json['description'],
      price: json['price'] ?? 0,
      stock: json['stock'] ?? 0,
      imageUrl: json['image_url'],
      isPinned: json['is_pinned'] ?? false,
    );
  }

  Product copyWith({bool? isPinned, int? stock}) {
    return Product(
      id: id,
      liveId: liveId,
      name: name,
      description: description,
      price: price,
      stock: stock ?? this.stock,
      imageUrl: imageUrl,
      isPinned: isPinned ?? this.isPinned,
    );
  }
}

class Order {
  final int id;
  final int buyerId;
  final int productId;
  final int liveId;
  final String deliveryName;
  final String deliveryPhone;
  final String deliveryDistrict;
  final String status;
  final DateTime createdAt;
  final Transaction? transaction;

  Order({
    required this.id,
    required this.buyerId,
    required this.productId,
    required this.liveId,
    required this.deliveryName,
    required this.deliveryPhone,
    required this.deliveryDistrict,
    required this.status,
    required this.createdAt,
    this.transaction,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] ?? 0,
      buyerId: json['buyer_id'] ?? 0,
      productId: json['product_id'] ?? 0,
      liveId: json['live_id'] ?? 0,
      deliveryName: json['delivery_name'] ?? '',
      deliveryPhone: json['delivery_phone'] ?? '',
      deliveryDistrict: json['delivery_district'] ?? '',
      status: json['status'] ?? 'pending',
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      transaction: json['transaction'] != null 
          ? Transaction.fromJson(json['transaction']) 
          : null,
    );
  }
}

class Transaction {
  final int id;
  final int orderId;
  final String? gatewayRef;
  final String idempotencyKey;
  final int amount;
  final String status;
  final String provider;
  final String phoneNumber;

  Transaction({
    required this.id,
    required this.orderId,
    this.gatewayRef,
    required this.idempotencyKey,
    required this.amount,
    required this.status,
    required this.provider,
    required this.phoneNumber,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'] ?? 0,
      orderId: json['order_id'] ?? 0,
      gatewayRef: json['gateway_ref'],
      idempotencyKey: json['idempotency_key'] ?? '',
      amount: json['amount'] ?? 0,
      status: json['status'] ?? 'pending',
      provider: json['provider'] ?? 'mtn',
      phoneNumber: json['phone_number'] ?? '',
    );
  }
}
