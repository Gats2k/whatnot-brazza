import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import 'live_player_view.dart';

import 'seller_dashboard_view.dart';

class LiveListView extends StatefulWidget {
  const LiveListView({Key? key}) : super(key: key);

  @override
  _LiveListViewState createState() => _LiveListViewState();
}


class _LiveListViewState extends State<LiveListView> {
  List<LiveStream> _lives = [];
  bool _isLoading = false;
  final TextEditingController _urlController = TextEditingController(text: ApiService.baseUrl);
  final TextEditingController _phoneController = TextEditingController(text: "+242065555555");
  final TextEditingController _nameController = TextEditingController(text: "Moussa Brazza");

  @override
  void initState() {
    super.initState();
    _refreshLives();
  }

  Future<void> _refreshLives() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Auto-register/login a dummy user if not already set
      if (ApiService.token == null) {
        try {
          await ApiService.login(_phoneController.text);
        } catch (e) {
          // If login fails (not registered), register first
          try {
            await ApiService.register(_phoneController.text, _nameController.text, "buyer");
            await ApiService.login(_phoneController.text);
          } catch (_) {}
        }
      }

      final lives = await ApiService.getActiveLives();
      setState(() {
        _lives = lives;
      });
    } catch (e) {
      print("Error loading lives: $e");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E2E),
          title: const Text("Configuration API & Profil", style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _urlController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: "URL du Back-end",
                    labelStyle: TextStyle(color: Colors.grey),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: "Nom complet de test",
                    labelStyle: TextStyle(color: Colors.grey),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: "Numéro de téléphone (+242...)",
                    labelStyle: TextStyle(color: Colors.grey),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Annuler", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF39FF14)),
              onPressed: () async {
                ApiService.baseUrl = _urlController.text;
                ApiService.token = null; // force login refresh
                Navigator.pop(context);
                await _refreshLives();
              },
              child: const Text("Enregistrer", style: TextStyle(color: Colors.black)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Premium dark style colors
    const backgroundColor = Color(0xFF0F0F1A);
    const cardColor = Color(0xFF1A1A2E);
    const neonPink = Color(0xFFFF007F);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: neonPink.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.live_tv, color: neonPink, size: 24),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Whatnot Brazza", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
                Text("Marchés de Brazzaville en direct", style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.storefront, color: Color(0xFF39FF14)),
            tooltip: "Espace Vendeur",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SellerDashboardView()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            onPressed: _showSettingsDialog,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshLives,
        color: neonPink,
        child: _isLoading && _lives.isEmpty
            ? const Center(child: CircularProgressIndicator(color: neonPink))
            : _lives.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _lives.length,
                    itemBuilder: (context, index) {
                      final live = _lives[index];
                      return _buildLiveCard(live, cardColor, neonPink);
                    },
                  ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.25),
        const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.video_library_outlined, size: 80, color: Colors.grey),
              SizedBox(height: 16),
              Text("Aucun live en cours pour le moment", style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  "Les vendeurs de Poto-Poto, Bacongo et du Marché Total préparent leurs flux. Tirez vers le bas pour actualiser.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveCard(LiveStream live, Color cardColor, Color neonPink) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => LivePlayerView(live: live),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  // Thumbnail placeholder with gradient
                  Container(
                    height: 180,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF2E1A47), Color(0xFF1F1235)],
                      ),
                    ),
                    child: Center(
                      child: Icon(Icons.shopping_bag_outlined, size: 64, color: neonPink.withValues(alpha: 0.3)),
                    ),
                  ),
                  // LIVE Indicator Badge
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.fiber_manual_record, size: 10, color: Colors.white),
                          SizedBox(width: 4),
                          Text("LIVE", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                  // Pinned info overlay (like Seller location)
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on, size: 12, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            live.seller?.fullName == "Maman Julie" ? "Poto-Poto" : "Bacongo",
                            style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      live.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: neonPink.withValues(alpha: 0.2),
                          child: Text(
                            (live.seller?.fullName ?? "V").substring(0, 1),
                            style: TextStyle(color: neonPink, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          live.seller?.fullName ?? "Vendeur Pilote",
                          style: const TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                        const Spacer(),
                        const Text(
                          "Rejoindre",
                          style: TextStyle(color: Color(0xFF39FF14), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_ios, size: 12, color: Color(0xFF39FF14)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

