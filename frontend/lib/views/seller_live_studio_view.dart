import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/websocket_service.dart';
import 'seller_qr_scanner_dialog.dart';

class SellerLiveStudioView extends StatefulWidget {
  final LiveStream live;

  const SellerLiveStudioView({super.key, required this.live});

  @override
  State<SellerLiveStudioView> createState() => _SellerLiveStudioViewState();
}

class _SellerLiveStudioViewState extends State<SellerLiveStudioView> {
  WebSocketService? _wsService;
  final List<Map<String, String>> _messages = [];
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<Product> _products = [];
  Product? _pinnedProduct;
  bool _isLoadingProducts = true;
  final int _viewerCount = 1;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _connectWebSocket();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await ApiService.getLiveProducts(widget.live.id);
      if (mounted) {
        setState(() {
          _products = products;
          _pinnedProduct = products.where((p) => p.isPinned).firstOrNull;
          _isLoadingProducts = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingProducts = false;
        });
      }
    }
  }

  void _connectWebSocket() {
    _wsService = WebSocketService(
      liveId: widget.live.id,
      onEventReceived: (message) {
        if (!mounted) return;

        final event = message['event'];
        if (event == 'chat_message') {
          setState(() {
            _messages.add({
              'type': 'user',
              'sender': message['sender'] ?? 'Anonyme',
              'text': message['message'] ?? '',
            });
          });
          _scrollToBottom();
        } else if (event == 'order_created') {
          setState(() {
            _messages.add({
              'type': 'purchase',
              'sender': 'NOTIFICATION VENTE',
              'text': '🎉 Nouvelle commande en cours pour ${message["product_name"] ?? "un article"} !',
            });
          });
          _scrollToBottom();
        } else if (event == 'product_pinned') {
          final pData = message['product'];
          if (pData != null) {
            final pinned = Product.fromJson(pData);
            setState(() {
              _pinnedProduct = pinned;
              _products = _products.map((p) => p.id == pinned.id ? pinned : Product(
                id: p.id,
                liveId: p.liveId,
                name: p.name,
                price: p.price,
                stock: p.stock,
                description: p.description,
                imageUrl: p.imageUrl,
                isPinned: false,
              )).toList();
            });
          }
        } else if (event == 'product_unpinned') {
          setState(() {
            _pinnedProduct = null;
            _products = _products.map((p) => Product(
              id: p.id,
              liveId: p.liveId,
              name: p.name,
              price: p.price,
              stock: p.stock,
              description: p.description,
              imageUrl: p.imageUrl,
              isPinned: false,
            )).toList();
          });
        }
      },
      onDisconnected: () {
        if (mounted) {
          setState(() {
            _messages.add({
              'type': 'system',
              'sender': 'Système',
              'text': 'Déconnecté du WebSocket live',
            });
          });
        }
      },
    );

    _wsService!.connect();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendChatMessage() {
    if (_chatController.text.trim().isEmpty) return;
    final senderName = "Vendeur (${widget.live.seller?.fullName ?? 'Maman Julie'})";
    _wsService?.sendChatMessage(senderName, _chatController.text.trim());
    _chatController.clear();
  }

  Future<void> _togglePinProduct(Product product) async {
    try {
      if (product.isPinned) {
        await ApiService.unpinProduct(product.id);
      } else {
        await ApiService.pinProduct(product.id);
      }
      _loadProducts();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showAddProductDialog() {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: "5");

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text("Nouveau Produit Flash", style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: "Nom de l'article", labelStyle: TextStyle(color: Colors.grey)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: "Prix (FCFA)", labelStyle: TextStyle(color: Colors.grey)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: stockCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: "Stock disponible", labelStyle: TextStyle(color: Colors.grey)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Annuler", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF39FF14)),
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty && priceCtrl.text.isNotEmpty) {
                try {
                  await ApiService.addProduct(
                    liveId: widget.live.id,
                    name: nameCtrl.text,
                    price: double.tryParse(priceCtrl.text) ?? 1000,
                    stock: int.tryParse(stockCtrl.text) ?? 1,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  _loadProducts();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              }
            },
            child: const Text("Créer & Épingler", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _endLive() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text("Mettre fin au Live ?", style: TextStyle(color: Colors.white)),
        content: const Text("Cette action arrêtera le flux vidéo pour tous les acheteurs.", style: TextStyle(color: Colors.grey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text("Non")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text("Terminer le Live", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ApiService.endLive(widget.live.id);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _wsService?.disconnect();
    _chatController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const neonGreen = Color(0xFF39FF14);
    const neonPink = Color(0xFFFF007F);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Camera / Stream Preview Simulation Box
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2E1A47), Color(0xFF0F0B1E)],
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.videocam, size: 80, color: Colors.white.withValues(alpha: 0.2)),
                  const SizedBox(height: 12),
                  const Text(
                    "Studio Vendeur - Caméra Active",
                    style: TextStyle(color: Colors.white54, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Flux envoyé à l'AWS IVS / Livepeer",
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),

          // 2. Top Bar Controls
          Positioned(
            top: 48,
            left: 16,
            right: 16,
            child: Row(
              children: [
                // Live Indicator
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.fiber_manual_record, color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text("🔴 EN DIRECT", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.remove_red_eye, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text("$_viewerCount acheteurs", style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ],
                  ),
                ),
                const Spacer(),
                // Scan Delivery QR Button
                IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: neonGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.qr_code_scanner, color: Colors.black, size: 20),
                  ),
                  tooltip: "Scanner un QR Code de livraison",
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => const SellerQrScannerDialog(),
                    );
                  },
                ),
                // End Live Button
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.withValues(alpha: 0.8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: _endLive,
                  child: const Text("QUITTER", style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),

          // 3. Bottom Controls Overlay (Products & Chat)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.black.withValues(alpha: 0.95), Colors.transparent],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 3.1 Pinned Product Live Status Banner
                  if (_pinnedProduct != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: neonPink),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.push_pin, color: neonPink, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "ÉPINGLÉ: ${_pinnedProduct!.name} - ${_pinnedProduct!.price} FCFA (Stock: ${_pinnedProduct!.stock})",
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: () => _togglePinProduct(_pinnedProduct!),
                            child: const Text("RETIRER", style: TextStyle(color: Colors.grey, fontSize: 11)),
                          ),
                        ],
                      ),
                    ),

                  // 3.2 Product Catalog Bar
                  SizedBox(
                    height: 50,
                    child: Row(
                      children: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: neonGreen,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: _showAddProductDialog,
                          icon: const Icon(Icons.add, color: Colors.black, size: 18),
                          label: const Text("Ajouter Produit", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 11)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _isLoadingProducts
                              ? const Center(child: CircularProgressIndicator(color: neonGreen))
                              : ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _products.length,
                                  itemBuilder: (context, index) {
                                    final p = _products[index];
                                    return Container(
                                      margin: const EdgeInsets.only(right: 8),
                                      child: ActionChip(
                                        backgroundColor: p.isPinned ? neonPink : const Color(0xFF1E1E2E),
                                        avatar: Icon(
                                          p.isPinned ? Icons.push_pin : Icons.shopping_bag,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                        label: Text(
                                          "${p.name} (${p.price} F)",
                                          style: const TextStyle(color: Colors.white, fontSize: 11),
                                        ),
                                        onPressed: () => _togglePinProduct(p),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // 3.3 Chat Box
                  SizedBox(
                    height: 140,
                    child: ListView.builder(
                      controller: _scrollController,
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        if (msg['type'] == 'purchase') {
                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: neonGreen.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              msg['text']!,
                              style: const TextStyle(color: neonGreen, fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            "${msg['sender']}: ${msg['text']}",
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        );
                      },
                    ),
                  ),

                  // 3.4 Chat Input Bar
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: TextField(
                            controller: _chatController,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            decoration: const InputDecoration(
                              hintText: "Répondre aux acheteurs...",
                              hintStyle: TextStyle(color: Colors.grey, fontSize: 12),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            ),
                            onSubmitted: (_) => _sendChatMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.send, color: neonGreen, size: 20),
                        onPressed: _sendChatMessage,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
