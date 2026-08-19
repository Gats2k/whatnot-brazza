# Plan de Spécifications Produit & Technique (PRD) - MVP Whatnot Brazza

Ce document détaille l'ensemble des tâches, de l'architecture et de la feuille de route pour le développement de la version minimale viable (MVP) de l'application de livestream shopping dédiée au marché de Brazzaville (Congo).

---

## 1. Vision du Produit & MVP

L'objectif est de transposer l'expérience conviviale et dynamique des marchés de Brazzaville (Poto-Poto, Bacongo, Marché Total) dans une application mobile de commerce en direct (*livestream shopping*), centrée sur la confiance, le paiement Mobile Money local et la fluidité réseau.

### Périmètre du MVP (Ce qui est inclus)
* Flux de streaming vidéo vertical temps réel optimisé pour la data mobile.
* Chat textuel en direct pour l'interaction vendeurs/acheteurs.
* Catalogue flash de produits à prix fixes (pas d'enchères complexes en V1).
* Achat instantané et sécurisé via Push USSD Mobile Money (**MTN MoMo** et **Airtel Money**).
* Notification d'achat en direct dans le chat.
* Gestion basique du statut des commandes côté vendeur et acheteur.

### Exclu du MVP (Pour les versions futures)
* Système d'enchères dynamiques avec timer (nécessite une latence < 1s).
* Paiement par carte bancaire.
* Algorithmes de recommandation (remplacés par une liste chronologique).
* Logistique intégrée et automatisée (remplacée par une mise en relation manuelle/téléphonique).

---

## 2. Parcours Utilisateur Cible (User Journey)

### Étape 1 : Découverte
* **Acheteur :** Ouvre l'application, voit la liste des lives en cours (Titre, Nom du vendeur, Quartier d'origine). Clique sur un live.
* **Système :** Connecte l'utilisateur au flux vidéo et au salon de discussion (WebSocket).

### Étape 2 : Présentation & Épinglage (Ping)
* **Vendeur :** Présente un article à la caméra. Clique sur son catalogue flash pour "épingler" l'article (ex: *Veste Zara - 15 000 FCFA*).
* **Système :** Fait apparaître une fiche produit éphémère en bas de l'écran de tous les spectateurs en temps réel.

### Étape 3 : Intention d'Achat
* **Acheteur :** Clique sur "Acheter" sur la fiche produit. Le live continue en arrière-plan. Un formulaire remonte (Bottom Sheet) demandant : Nom, Numéro de téléphone, et Quartier de livraison (Menu déroulant).

### Étape 4 : Paiement Mobile Money
* **Acheteur :** Choisit son opérateur (MTN ou Airtel) et valide.
* **Système (Back-end) :** Envoie une requête de paiement à la passerelle (Push USSD).
* **Acheteur :** Reçoit le pop-up officiel de son opérateur sur son téléphone, saisit son code PIN secret et valide le débit.

### Étape 5 : Confirmation en Direct
* **Système :** Reçoit le Webhook de confirmation de paiement. Séquestre les fonds.
* **Chat :** Publie automatiquement un message stylisé : *"Félicitations à [Nom] qui a acheté la Veste Zara ! 🎉"*.
* **Vendeur :** Reçoit une alerte sonore et visuelle. Le stock de l'article passe à 0. Il met l'article physiquement de côté.

---

## 3. Architecture Technique Référant

### Stack Technique Retenue
* **Application Mobile (Front-End) :** Flutter (Dart) - pour une compatibilité Android et iOS fluide et performante sur les animations et le lecteur vidéo.
* **Back-End API :** Python (FastAPI ou Flask) ou Node.js (TypeScript).
* **Temps Réel (Chat et Événements) :** WebSockets via Socket.io.
* **Base de Données :** PostgreSQL (Garantie ACID pour la cohérence des transactions financières et des stocks).
* **Infrastructure Vidéo (Streaming PaaS) :** Amazon IVS (Interactive Video Service) ou Livepeer. Configuration du flux en HLS adaptatif (débit variable selon la qualité du réseau Airtel/MTN).
* **Passerelle de Paiement :** Intégration d'un agrégateur d'Afrique Centrale (Cinpay, Fedapay, TouchPay) supportant les API MTN MoMo et Airtel Money Congo.

---

## 4. Backlog de Travail (WBS - Work Breakdown Structure)

### Étape 1 : Conception & Design UI/UX
- [ ] Maquettage des écrans Acheteur : Liste des lives, Écran principal du Live (Vidéo + Chat + Fiche produit), Formulaire d'achat (Bottom Sheet).
- [ ] Maquettage des écrans Vendeur : Tableau de bord de création de live, Interface de gestion du catalogue flash pendant le live.
- [ ] Définition de la charte graphique (couleurs épurées, typographies lisibles sur petits écrans).

### Étape 2 : Développement Back-End & Base de Données
- [ ] Modélisation de la base de données PostgreSQL (Tables : `Users`, `Lives`, `Products`, `Orders`, `Transactions`).
- [ ] Développement des API d'authentification simplifiée (par numéro de téléphone).
- [ ] Configuration du serveur WebSocket pour le chat en temps réel et la diffusion des événements (Ping produit, notification d'achat).
- [ ] Intégration de l'API de l'agrégateur de paiement Mobile Money (Gestion du Push USSD et écoute des Webhooks de confirmation).
- [ ] Intégration du SDK/API de streaming (Amazon IVS) pour générer les clés de flux (*Stream Keys*) uniques pour les vendeurs.

### Étape 3 : Développement Application Mobile (Front-End)
- [ ] Intégration du lecteur vidéo adapté au protocole HLS adaptatif.
- [ ] Implémentation de l'interface du chat en direct synchronisée avec les WebSockets.
- [ ] Développement du tunnel d'achat express (Saisie des coordonnées + Choix de l'opérateur).
- [ ] Interface Vendeur : Module caméra de streaming et gestion du catalogue à la volée.

### Étape 4 : Logistique & Processus Opérationnels
- [ ] Rédaction des critères de sélection pour les 10 premiers vendeurs pilotes (Sélection manuelle à Poto-Poto / Moungali).
- [ ] Partenariat avec un réseau de 3 à 5 livreurs à moto indépendants à Brazzaville.
- [ ] Définition des zones et tarifs fixes de livraison par arrondissement (Makélékélé, Talangaï, Ouenzé, etc.).

### Étape 5 : Phase de Tests & Lancement Pilote
- [ ] Tests en conditions réelles de réseau mobile (Data 3G/4G Airtel & MTN à Brazzaville) pour valider la compression vidéo.
- [ ] Simulation de transactions financières réelles avec des montants minimes (100 FCFA).
- [ ] Lancement du premier live pilote "Crash Test" avec un vendeur sélectionné.
