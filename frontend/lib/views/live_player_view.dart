import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/websocket_service.dart';

class LivePlayerView extends StatefulWidget {
  final LiveStream live;
  const LivePlayerView({Key? key, required this.live}) : super(key: key);

  @override
  _LivePlayerViewState createState() => _LivePlayerViewState();
}

class _LivePlayerViewState extends State<LivePlayerView> {
  // Video Player
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isVideoError = false;

  // WebSockets & Chat
  WebSocketService? _wsService;
  final List<Map<String, String>> _messages = [];
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // Active Pinned Product
  Product? _pinnedProduct;

  @override
  void initState() {
    super.initState();
    _initVideoPlayer();
    _connectWebSocket();
  }

  void _initVideoPlayer() {
    // If the playback url is mock or absent, use a public HLS or MP4 stream for a robust demo.
    String url = widget.live.playbackUrl ?? "";
    if (url.isEmpty || url.contains("mock-ivs-playback.brazza.live")) {
      // Fallback HLS stream for demo
      url = "https://playertest.longtailvideo.com/adaptive/bipbop/bipbop.m3u8";
    }

    _videoController = VideoPlayerController.networkUrl(Uri.parse(url))
      ..initialize().then((_) {
        setState(() {
          _isVideoInitialized = true;
          _videoController!.setLooping(true);
          _videoController!.play();
        });
      }).catchError((error) {
        print("[VIDEO ERROR] $error");
        // Fallback to MP4 standard loop if HLS decoder fails on emulator
        _videoController = VideoPlayerController.networkUrl(
          Uri.parse("https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4")
        )..initialize().then((_) {
            setState(() {
              _isVideoInitialized = true;
              _videoController!.setLooping(true);
              _videoController!.play();
            });
          }).catchError((_) {
            setState(() {
              _isVideoError = true;
            });
          });
      });
  }

  void _connectWebSocket() {
    _wsService = WebSocketService(
      liveId: widget.live.id,
      onEventReceived: (event) {
        setState(() {
          final eventType = event['event'];
          
          if (eventType == 'chat_message') {
            _messages.add({
              'type': 'chat',
              'sender': event['user_name'] ?? 'Anonyme',
              'text': event['content'] ?? '',
            });
            _scrollToBottom();
          } 
          else if (eventType == 'product_pinned') {
            _pinnedProduct = Product.fromJson(event['product']);
            _messages.add({
              'type': 'system',
              'sender': 'Système',
              'text': '📌 Le vendeur présente : ${_pinnedProduct!.name} à ${_pinnedProduct!.price} FCFA !',
            });
            _scrollToBottom();
          } 
          else if (eventType == 'product_unpinned') {
            _pinnedProduct = null;
          } 
          else if (eventType == 'purchase_notification') {
            _messages.add({
              'type': 'purchase',
              'sender': 'Achat 🎉',
              'text': event['message'] ?? '',
            });
            // Update local product stock to 0 if matches pinned
            if (_pinnedProduct != null && _pinnedProduct!.id == event['product_id']) {
              _pinnedProduct = _pinnedProduct!.copyWith(stock: 0);
            }
            _scrollToBottom();
          }
        });
      },
      onDisconnected: () {
        print("[WEBSOCKET] Retrying connection...");
        // Auto retry after 3 seconds
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) _connectWebSocket();
        });
      },
    );
    _wsService!.connect();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendChatMessage() {
    if (_chatController.text.trim().isNotEmpty && ApiService.currentUser != null) {
      _wsService!.sendChatMessage(
        ApiService.currentUser!.fullName,
        _chatController.text.trim(),
      );
      _chatController.clear();
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _wsService?.disconnect();
    _chatController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // --- RENDER ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Live stream background player
          Positioned.fill(
            child: _isVideoInitialized
                ? AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio,
                    child: VideoPlayer(_videoController!),
                  )
                : _isVideoError
                    ? const Center(
                        child: Text("Flux vidéo indisponible", style: TextStyle(color: Colors.white)),
                      )
                    : const Center(
                        child: CircularProgressIndicator(color: Color(0xFFFF007F)),
                      ),
          ),
          
          // Dark gradient overlay for chat readability
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.8),
                  ],
                ),
              ),
            ),
          ),

          // 2. Stream Header Info
          Positioned(
            top: 48,
            left: 16,
            right: 16,
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: const Color(0xFFFF007F),
                          child: Text(
                            (widget.live.seller?.fullName ?? "V").substring(0, 1),
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.live.seller?.fullName ?? "Vendeur Pilote",
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                widget.live.title,
                                style: const TextStyle(color: Colors.grey, fontSize: 10),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.remove_red_eye, color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text("12", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Chat and Bottom UI Overlay
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 3.1 Pinned Product Fiche Overlay
                if (_pinnedProduct != null) _buildPinnedProductCard(),
                
                // 3.2 Chat Feed Box
                SizedBox(
                  height: 200,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      return _buildChatBubble(msg);
                    },
                  ),
                ),
                
                // 3.3 Text Input & Action Panel
                _buildInputPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinnedProductCard() {
    final isSoldOut = _pinnedProduct!.stock <= 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, -4))
        ],
      ),
      child: Row(
        children: [
          // Image preview or placeholder
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.shopping_bag, color: Color(0xFFFF007F)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _pinnedProduct!.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Text(
                  "${_pinnedProduct!.price} FCFA",
                  style: const TextStyle(color: Color(0xFF39FF14), fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isSoldOut ? Colors.grey : const Color(0xFF39FF14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onPressed: isSoldOut ? null : () => _showPurchaseBottomSheet(),
            child: Text(
              isSoldOut ? "ÉPUISÉ" : "ACHETER",
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBubble(Map<String, String> msg) {
    if (msg['type'] == 'system') {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.blue.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          msg['text']!,
          style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 12, fontStyle: FontStyle.italic),
        ),
      );
    } 
    
    if (msg['type'] == 'purchase') {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [const Color(0xFF39FF14).withValues(alpha: 0.15), Colors.black.withValues(alpha: 0.7)],
          ),
          border: Border.all(color: const Color(0xFF39FF14).withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          msg['text']!,
          style: const TextStyle(color: Color(0xFF39FF14), fontSize: 12, fontWeight: FontWeight.bold),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: "${msg['sender']}: ",
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70, fontSize: 13),
            ),
            TextSpan(
              text: msg['text'],
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputPanel() {
    return Container(
      color: Colors.black.withValues(alpha: 0.85),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _chatController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: "Discuter avec le vendeur...",
                    hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: InputBorder.none,
                  ),
                  onSubmitted: (_) => _sendChatMessage(),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.send, color: Color(0xFFFF007F)),
              onPressed: _sendChatMessage,
            ),
            // WhatsApp fallback emergency button
            IconButton(
              icon: const Icon(Icons.phone_android, color: Colors.green),
              tooltip: "Acheter sur WhatsApp",
              onPressed: () {
                // Pre-filled WhatsApp direct link mockup
                final message = "Bonjour, je souhaite acheter le produit ${_pinnedProduct?.name ?? 'un article'} sur Whatnot Brazza.";
                final encodedUrl = Uri.encodeComponent(message);
                // ignore: unused_local_variable
                final whatsappUrl = "https://wa.me/242065555555?text=$encodedUrl";
                
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    backgroundColor: const Color(0xFF1E1E2E),
                    title: const Row(
                      children: [
                        Icon(Icons.chat_bubble, color: Colors.green),
                        SizedBox(width: 8),
                        Text("Achat de Secours WhatsApp", style: TextStyle(color: Colors.white, fontSize: 16)),
                      ],
                    ),
                    content: const Text(
                      "Le réseau mobile rencontre des perturbations. Nous vous redirigeons vers WhatsApp pour finaliser l'achat en direct avec le vendeur.",
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text("Fermer", style: TextStyle(color: Colors.grey)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                        onPressed: () => Navigator.pop(context),
                        child: const Text("Ouvrir WhatsApp", style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- BUYING BOTTOM SHEET ---
  void _showPurchaseBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return PurchaseBottomSheet(product: _pinnedProduct!, liveId: widget.live.id);
      },
    );
  }
}

class PurchaseBottomSheet extends StatefulWidget {
  final Product product;
  final int liveId;
  const PurchaseBottomSheet({Key? key, required this.product, required this.liveId}) : super(key: key);

  @override
  _PurchaseBottomSheetState createState() => _PurchaseBottomSheetState();
}

class _PurchaseBottomSheetState extends State<PurchaseBottomSheet> {
  // Page state: 'form', 'loading', 'paid', 'delivered', 'error'
  String _pageState = 'form';
  String _errorMessage = '';
  Order? _createdOrder;
  String? _qrToken;
  
  // Timer for Push USSD simulation
  int _countdown = 45;
  Timer? _timer;

  // Form Controllers
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(text: "Moussa Brazza");
  final _phoneController = TextEditingController(text: "+242055555555");
  final _momoPhoneController = TextEditingController(text: "+242065555555");
  final _landmarkController = TextEditingController(text: "En face de la boulangerie Poto-Poto");
  String _selectedDistrict = 'Poto-Poto';
  String _selectedProvider = 'mtn';

  final List<String> _districts = ['Poto-Poto', 'Bacongo', 'Moungali', 'Talangaï', 'Ouenzé', 'Makélékélé', 'Total'];

  void _startCountdown() {
    _countdown = 45;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) return;
      
      setState(() {
        if (_countdown > 0) {
          _countdown--;
        } else {
          _timer?.cancel();
          _pageState = 'error';
          _errorMessage = "Délai de validation USSD expiré. Veuillez réessayer.";
        }
      });

      // Poll the API periodically to check if payment succeeded (simulate webhook catch)
      if (_countdown % 3 == 0 && _createdOrder != null) {
        try {
          final updatedOrder = await ApiService.getOrderDetails(_createdOrder!.id);
          if (updatedOrder.status == 'paid') {
            _timer?.cancel();
            final qrToken = await ApiService.getDeliveryQrToken(_createdOrder!.id);
            setState(() {
              _createdOrder = updatedOrder;
              _qrToken = qrToken;
              _pageState = 'paid';
            });
          }
        } catch (_) {}
      }
    });
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _pageState = 'loading';
    });

    try {
      final order = await ApiService.createOrder(
        productId: widget.product.id,
        deliveryName: _nameController.text.trim(),
        deliveryPhone: _phoneController.text.trim(),
        deliveryDistrict: _selectedDistrict,
        paymentProvider: _selectedProvider,
        paymentPhone: _momoPhoneController.text.trim(),
      );

      setState(() {
        _createdOrder = order;
      });

      _startCountdown();
    } catch (e) {
      setState(() {
        _pageState = 'error';
        _errorMessage = e.toString().replaceAll("Exception: ", "");
      });
    }
  }

  Future<void> _mockDriverScan() async {
    if (_createdOrder == null || _qrToken == null) return;
    
    setState(() {
      _pageState = 'loading';
    });

    try {
      final success = await ApiService.verifyDelivery(_createdOrder!.id, _qrToken!);
      if (success) {
        setState(() {
          _pageState = 'delivered';
        });
      }
    } catch (e) {
      setState(() {
        _pageState = 'error';
        _errorMessage = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _momoPhoneController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF151528),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[600], borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 16),
            if (_pageState == 'form') _buildFormState(),
            if (_pageState == 'loading') _buildLoadingState(),
            if (_pageState == 'paid') _buildPaidState(),
            if (_pageState == 'delivered') _buildDeliveredState(),
            if (_pageState == 'error') _buildErrorState(),
          ],
        ),
      ),
    );
  }

  Widget _buildFormState() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Finaliser l'achat - ${widget.product.name}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            "Montant total : ${widget.product.price} FCFA (+ Livraison)",
            style: const TextStyle(color: Color(0xFF39FF14), fontWeight: FontWeight.bold),
          ),
          const Divider(height: 24, color: Colors.grey),
          
          // Nom complet
          TextFormField(
            controller: _nameController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration("Nom complet de livraison"),
            validator: (val) => val == null || val.isEmpty ? "Veuillez entrer votre nom" : null,
          ),
          const SizedBox(height: 12),
          
          // Téléphone
          TextFormField(
            controller: _phoneController,
            style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.phone,
            decoration: _inputDecoration("Téléphone de livraison (Airtel/MTN)"),
            validator: (val) => val == null || !val.startsWith("+242") ? "Format requis: +242XXXXXXXXX" : null,
          ),
          const SizedBox(height: 12),

          // Quartier Dropdown
          DropdownButtonFormField<String>(
            initialValue: _selectedDistrict,
            dropdownColor: const Color(0xFF1E1E2E),
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration("Arrondissement / Quartier"),
            items: _districts.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
            onChanged: (val) => setState(() => _selectedDistrict = val!),
          ),
          const SizedBox(height: 12),

          // Point de repère
          TextFormField(
            controller: _landmarkController,
            style: const TextStyle(color: Colors.white),
            decoration: _inputDecoration("Point de repère (Landmark)"),
            validator: (val) => val == null || val.isEmpty ? "Veuillez préciser un point de repère" : null,
          ),
          const SizedBox(height: 16),
          const Text("Moyen de paiement Mobile Money", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),

          // MoMo selection row
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text("MTN MoMo"),
                  selectedColor: const Color(0xFFFFD700),
                  selected: _selectedProvider == 'mtn',
                  onSelected: (val) => setState(() => _selectedProvider = 'mtn'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ChoiceChip(
                  label: const Text("Airtel Money"),
                  selectedColor: const Color(0xFFFF6347),
                  selected: _selectedProvider == 'airtel',
                  onSelected: (val) => setState(() => _selectedProvider = 'airtel'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // MoMo Phone
          TextFormField(
            controller: _momoPhoneController,
            style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.phone,
            decoration: _inputDecoration("Numéro Mobile Money débité"),
            validator: (val) => val == null || !val.startsWith("+242") ? "Format requis: +242XXXXXXXXX" : null,
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF39FF14)),
              onPressed: _submitOrder,
              child: const Text("Payer & Valider la commande", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            const CircularProgressIndicator(color: Color(0xFFFF007F)),
            const SizedBox(height: 20),
            const Text(
              "En attente du pop-up sur votre téléphone...",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Text(
              "Saisissez votre code PIN secret sur le pop-up USSD Mobile Money. Temps restant : $_countdown s",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaidState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF39FF14), size: 64),
            const SizedBox(height: 16),
            const Text(
              "Paiement validé avec succès !",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 8),
            const Text(
              "Présentez ce QR Code au livreur à moto à son arrivée pour valider la livraison et débloquer les fonds du séquestre.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            // QR Code rendering
            if (_qrToken != null)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(12),
                child: QrImageView(
                  data: _qrToken!,
                  version: QrVersions.auto,
                  size: 200.0,
                ),
              ),
            const SizedBox(height: 20),
            // Dev mock scanner trigger button
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF39FF14)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              icon: const Icon(Icons.motorcycle, color: Color(0xFF39FF14)),
              label: const Text("Simuler le scan du livreur (Test)", style: TextStyle(color: Color(0xFF39FF14))),
              onPressed: _mockDriverScan,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveredState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            const Icon(Icons.celebration, color: Color(0xFFFFD700), size: 72),
            const SizedBox(height: 16),
            const Text(
              "Merci pour votre achat !",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
            ),
            const SizedBox(height: 8),
            const Text(
              "Livraison validée par QR Code. Les fonds ont été transférés de façon sécurisée au vendeur. À bientôt sur Whatnot Brazza !",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF007F)),
                onPressed: () => Navigator.pop(context),
                child: const Text("Fermer", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 64),
            const SizedBox(height: 16),
            const Text("Erreur de transaction", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Text(_errorMessage, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _pageState = 'form';
                      });
                    },
                    child: const Text("Réessayer", style: TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () {
                      // WhatsApp redirection fallback
                      Navigator.pop(context);
                    },
                    child: const Text("WhatsApp", style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.grey, fontSize: 13),
      enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
      focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFFF007F))),
    );
  }
}

