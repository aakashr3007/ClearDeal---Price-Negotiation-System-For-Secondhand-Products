import 'package:flutter/material.dart';
import '../models/product_model.dart';

class ProductService with ChangeNotifier {
  List<Product> _products = [];
  Product? _selectedProduct;

  List<Product> get products => _products;
  Product? get selectedProduct => _selectedProduct;

  // Load sample products with their own bids
  void loadProducts() {
    _products = [
      Product(
        id: '1',
        title: 'iPhone 13 Pro 256GB',
        description: 'Brand new iPhone 13 Pro, never used',
        images: ['https://via.placeholder.com/400/3A86FF/FFFFFF?text=iPhone'],
        baseCost: 75000,
        platformFee: 500,
        shippingCost: 200,
        sellerProfit: 5000,
        taxes: 1800,
        sellerName: 'TechGuru',
        category: 'Electronics',
        location: 'Mumbai',
        isVerified: true,
        postedDate: DateTime.now().subtract(Duration(days: 2)),
        rating: 4.8,
        reviews: 42,
        views: 245,
        bids: [
          Bid(
            id: 'bid1_1',
            bidderId: 'user1',
            bidderName: 'Rajesh Kumar',
            amount: 85000,
            timestamp: DateTime.now().subtract(Duration(hours: 2)),
            isTopBid: true,
          ),
          Bid(
            id: 'bid1_2',
            bidderId: 'user2',
            bidderName: 'Priya Sharma',
            amount: 82000,
            timestamp: DateTime.now().subtract(Duration(hours: 3)),
          ),
          Bid(
            id: 'bid1_3',
            bidderId: 'user3',
            bidderName: 'Amit Patel',
            amount: 80000,
            timestamp: DateTime.now().subtract(Duration(hours: 5)),
          ),
        ],
        isAuction: true,
        auctionEndDate: DateTime.now().add(Duration(days: 2)),
      ),
      Product(
        id: '2',
        title: 'Leather Sofa Set',
        description: '3 seater sofa with 2 chairs, excellent condition',
        images: ['https://via.placeholder.com/400/FF6B6B/FFFFFF?text=Sofa'],
        baseCost: 25000,
        platformFee: 300,
        shippingCost: 1500,
        sellerProfit: 6000,
        taxes: 2700,
        sellerName: 'HomeDecor',
        category: 'Furniture',
        location: 'Delhi',
        isVerified: true,
        postedDate: DateTime.now().subtract(Duration(days: 1)),
        rating: 4.5,
        reviews: 18,
        views: 89,
        bids: [
          Bid(
            id: 'bid2_1',
            bidderId: 'user4',
            bidderName: 'Sneha Verma',
            amount: 35000,
            timestamp: DateTime.now().subtract(Duration(hours: 1)),
            isTopBid: true,
          ),
          Bid(
            id: 'bid2_2',
            bidderId: 'user5',
            bidderName: 'Vikram Singh',
            amount: 32000,
            timestamp: DateTime.now().subtract(Duration(hours: 2)),
          ),
        ],
        isAuction: true,
        auctionEndDate: DateTime.now().add(Duration(days: 3)),
      ),
      Product(
        id: '3',
        title: 'Mountain Bike',
        description: '21 gear mountain bike, recently serviced',
        images: ['https://via.placeholder.com/400/4ECDC4/FFFFFF?text=Bike'],
        baseCost: 8000,
        platformFee: 200,
        shippingCost: 500,
        sellerProfit: 2500,
        taxes: 900,
        sellerName: 'SportsKing',
        category: 'Sports',
        location: 'Bangalore',
        postedDate: DateTime.now().subtract(Duration(days: 3)),
        rating: 4.7,
        reviews: 24,
        views: 56,
        bids: [
          Bid(
            id: 'bid3_1',
            bidderId: 'user6',
            bidderName: 'Rahul Mehta',
            amount: 12000,
            timestamp: DateTime.now().subtract(Duration(hours: 4)),
            isTopBid: true,
          ),
        ],
        isAuction: true,
        auctionEndDate: DateTime.now().add(Duration(days: 1)),
      ),
      Product(
        id: '4',
        title: 'Samsung 4K Smart TV',
        description: '55 inch, 2023 model, wall mount included',
        images: ['https://via.placeholder.com/400/FF9E6D/FFFFFF?text=TV'],
        baseCost: 38000,
        platformFee: 450,
        shippingCost: 300,
        sellerProfit: 4000,
        taxes: 1620,
        sellerName: 'ElectroWorld',
        category: 'Electronics',
        location: 'Chennai',
        isVerified: true,
        postedDate: DateTime.now().subtract(Duration(days: 1)),
        rating: 4.9,
        reviews: 36,
        views: 210,
        bids: [], // No bids yet
        isAuction: true,
        auctionEndDate: DateTime.now().add(Duration(days: 5)),
      ),
    ];
    notifyListeners();
  }

  // Select a product for viewing
  void selectProduct(String productId) {
    _selectedProduct = _products.firstWhere((product) => product.id == productId);
    notifyListeners();
  }

  // Clear selected product
  void clearSelectedProduct() {
    _selectedProduct = null;
    notifyListeners();
  }

  // Place a bid on a specific product
  Future<void> placeBid({
    required String productId,
    required String bidderId,
    required String bidderName,
    required double amount,
  }) async {
    final productIndex = _products.indexWhere((p) => p.id == productId);
    if (productIndex == -1) return;

    // Check if bid is higher than current bid
    final product = _products[productIndex];
    if (product.bids.isNotEmpty && amount <= product.currentBid) {
      throw Exception('Bid must be higher than current bid');
    }

    // Create new bid
    final newBid = Bid(
      id: 'bid${DateTime.now().millisecondsSinceEpoch}',
      bidderId: bidderId,
      bidderName: bidderName,
      amount: amount,
      timestamp: DateTime.now(),
      isTopBid: true,
    );

    // Update product with new bid
    final updatedProduct = product.addBid(newBid);
    _products[productIndex] = updatedProduct;
    
    // Update selected product if it's the same
    if (_selectedProduct?.id == productId) {
      _selectedProduct = updatedProduct;
    }

    notifyListeners();
  }

  // Get bids for a specific product
  List<Bid> getProductBids(String productId) {
    final product = _products.firstWhere((p) => p.id == productId);
    return product.bids;
  }

  // Get top bidders for a specific product
  List<Bid> getProductTopBidders(String productId) {
    final product = _products.firstWhere((p) => p.id == productId);
    return product.topBidders;
  }

  // Get recent bids for a specific product
  List<Bid> getProductRecentBids(String productId) {
    final product = _products.firstWhere((p) => p.id == productId);
    return product.recentBids;
  }

  // Check if user has bid on a product
  bool hasUserBidOnProduct(String productId, String userId) {
    final product = _products.firstWhere((p) => p.id == productId);
    return product.bids.any((bid) => bid.bidderId == userId);
  }

  // Get user's bid on a product
  Bid? getUserBidOnProduct(String productId, String userId) {
    final product = _products.firstWhere((p) => p.id == productId);
    return product.bids.firstWhere((bid) => bid.bidderId == userId);
  }
}