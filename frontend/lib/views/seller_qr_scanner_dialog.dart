import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/api_service.dart';

class SellerQrScannerDialog extends StatefulWidget {
  final int? orderId;
  const SellerQrScannerDialog({super.key, this.orderId});

  @override
  State<SellerQrScannerDialog> createState() => _SellerQrScannerDialogState();
}

class _SellerQrScannerDialogState extends State<SellerQrScannerDialog> {
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualTokenController = TextEditingController();
  final TextEditingController _orderIdController = TextEditingController();
  
  bool _isProcessing = false;
  String? _statusMessage;
  bool _isSuccess = false;

  @override
  void initState() {
    super.initState();
    if (widget.orderId != null) {
      _orderIdController.text = widget.orderId.toString();
    }
  }

  @override
  void dispose() {
    _scannerController.dispose();
    _manualTokenController.dispose();
    _orderIdController.dispose();
    super.dispose();
  }

  Future<void> _verifyToken(int orderId, String token) async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _statusMessage = "Vérification de la signature du QR Code...";
      _isSuccess = false;
    });

    try {
      final success = await ApiService.verifyDelivery(orderId, token);
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _isSuccess = success;
          _statusMessage = success 
              ? "✅ LIVRAISON VALIDÉE !\nFonds Mobile Money débloqués pour le Vendeur."
              : "❌ Validation échouée";
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _isSuccess = false;
          _statusMessage = "❌ Erreur: ${e.toString().replaceAll('Exception: ', '')}";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const neonGreen = Color(0xFF39FF14);
    const cardBg = Color(0xFF1E1E2E);

    return Dialog(
      backgroundColor: cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.qr_code_scanner, color: neonGreen, size: 24),
                      SizedBox(width: 8),
                      Text(
                        "Scanner Livraison",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Order ID input if not prefilled
              if (widget.orderId == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _orderIdController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: "ID de Commande",
                      labelStyle: const TextStyle(color: Colors.grey),
                      filled: true,
                      fillColor: Colors.black38,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

              // Camera Scanner View Box
              Container(
                height: 220,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: neonGreen.withValues(alpha: 0.5), width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: MobileScanner(
                    controller: _scannerController,
                    onDetect: (capture) {
                      final List<Barcode> barcodes = capture.barcodes;
                      for (final barcode in barcodes) {
                        if (barcode.rawValue != null) {
                          final targetOrderId = int.tryParse(_orderIdController.text) ?? 1;
                          _verifyToken(targetOrderId, barcode.rawValue!);
                          break;
                        }
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),
              const Text(
                "Positionnez le QR Code de l'acheteur devant la caméra",
                style: TextStyle(color: Colors.grey, fontSize: 12),
                textAlign: TextAlign.center,
              ),

              const Divider(color: Colors.white12, height: 24),

              // Fallback Manual Token input (for testing on Web/Emulators without camera)
              ExpansionTile(
                title: const Text("Simulation / Saisie Manuelle Token", style: TextStyle(color: Colors.grey, fontSize: 13)),
                trailing: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _manualTokenController,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            decoration: InputDecoration(
                              hintText: "Coller le token JWT...",
                              hintStyle: const TextStyle(color: Colors.grey),
                              filled: true,
                              fillColor: Colors.black38,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: neonGreen,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                          onPressed: _isProcessing
                              ? null
                              : () {
                                  final orderId = int.tryParse(_orderIdController.text) ?? 1;
                                  if (_manualTokenController.text.isNotEmpty) {
                                    _verifyToken(orderId, _manualTokenController.text.trim());
                                  }
                                },
                          child: const Text("Valider", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Status Message Result Area
              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _isSuccess ? Colors.green.withValues(alpha: 0.2) : Colors.red.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _isSuccess ? Colors.green : Colors.red),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: TextStyle(
                      color: _isSuccess ? neonGreen : Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
