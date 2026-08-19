import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiService {
  // Automatically select localhost on Web/Desktop, or 10.0.2.2 on Android Emulator.
  static String baseUrl = kIsWeb ? "http://localhost:8000/api/v1" : "http://10.0.2.2:8000/api/v1";
  static String? token;
  static User? currentUser;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  // --- AUTH SERVICES ---
  static Future<User> register(String phoneNumber, String fullName, String role) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'phone_number': phoneNumber,
        'full_name': fullName,
        'role': role,
      }),
    );

    if (response.statusCode == 200) {
      return User.fromJson(jsonDecode(response.body));
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Registration failed';
      throw Exception(error);
    }
  }

  static Future<bool> login(String phoneNumber) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'phone_number': phoneNumber,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      token = data['access_token'];
      
      // Fetch details of the logged in user
      // For V1, we simulate fetching user info from token payload or endpoint
      // We'll set a temporary current user profile
      currentUser = User(id: 1, phoneNumber: phoneNumber, fullName: "Acheteur Brazza", role: "buyer");
      return true;
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Login failed';
      throw Exception(error);
    }
  }

  static void logout() {
    token = null;
    currentUser = null;
  }

  // --- LIVES SERVICES ---
  static Future<List<LiveStream>> getActiveLives() async {
    final response = await http.get(
      Uri.parse('$baseUrl/lives'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> body = jsonDecode(response.body);
      return body.map((item) => LiveStream.fromJson(item)).toList();
    } else {
      throw Exception('Impossible de charger les lives actifs');
    }
  }

  static Future<LiveStream> getLiveDetail(int liveId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/lives/$liveId'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return LiveStream.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Impossible de charger les détails du live');
    }
  }

  // --- PRODUCTS SERVICES ---
  static Future<List<Product>> getLiveProducts(int liveId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/lives/$liveId/products'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      final List<dynamic> body = jsonDecode(response.body);
      return body.map((item) => Product.fromJson(item)).toList();
    } else {
      throw Exception('Impossible de charger le catalogue produits');
    }
  }

  // --- ORDERS SERVICES ---
  static Future<Order> createOrder({
    required int productId,
    required String deliveryName,
    required String deliveryPhone,
    required String deliveryDistrict,
    required String paymentProvider,
    required String paymentPhone,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/orders'),
      headers: _headers,
      body: jsonEncode({
        'product_id': productId,
        'delivery_name': deliveryName,
        'delivery_phone': deliveryPhone,
        'delivery_district': deliveryDistrict,
        'payment_provider': paymentProvider,
        'payment_phone': paymentPhone,
      }),
    );

    if (response.statusCode == 201) {
      return Order.fromJson(jsonDecode(response.body));
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur lors de la création de la commande';
      throw Exception(error);
    }
  }

  static Future<Order> getOrderDetails(int orderId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/orders/$orderId'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return Order.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Impossible de charger les détails de la commande');
    }
  }

  static Future<String> getDeliveryQrToken(int orderId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/orders/$orderId/delivery-qr'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body)['qr_token'];
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur QR Code';
      throw Exception(error);
    }
  }

  static Future<bool> verifyDelivery(int orderId, String qrToken) async {
    final response = await http.post(
      Uri.parse('$baseUrl/orders/$orderId/verify-delivery'),
      headers: _headers,
      body: jsonEncode({
        'qr_token': qrToken,
      }),
    );

    if (response.statusCode == 200) {
      return true;
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur lors de la validation';
      throw Exception(error);
    }
  }

  // --- SELLER SERVICES ---
  static Future<LiveStream> createLive(String title, String? streamUrl) async {
    final response = await http.post(
      Uri.parse('$baseUrl/lives'),
      headers: _headers,
      body: jsonEncode({
        'title': title,
        'stream_url': streamUrl ?? 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
      }),
    );

    if (response.statusCode == 200) {
      return LiveStream.fromJson(jsonDecode(response.body));
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur lors du lancement du Live';
      throw Exception(error);
    }
  }

  static Future<bool> endLive(int liveId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/lives/$liveId/end'),
      headers: _headers,
    );

    return response.statusCode == 200;
  }

  static Future<Product> addProduct({
    required int liveId,
    required String name,
    required double price,
    required int stock,
    String? description,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/lives/$liveId/products'),
      headers: _headers,
      body: jsonEncode({
        'name': name,
        'price': price,
        'stock': stock,
        'description': description ?? '',
      }),
    );

    if (response.statusCode == 200) {
      return Product.fromJson(jsonDecode(response.body));
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur lors de la création du produit';
      throw Exception(error);
    }
  }

  static Future<Product> pinProduct(int productId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/products/$productId/pin'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return Product.fromJson(jsonDecode(response.body));
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur lors de l’épinglage du produit';
      throw Exception(error);
    }
  }

  static Future<Product> unpinProduct(int productId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/products/$productId/unpin'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return Product.fromJson(jsonDecode(response.body));
    } else {
      final error = jsonDecode(response.body)['detail'] ?? 'Erreur lors du désépinglage du produit';
      throw Exception(error);
    }
  }
}

