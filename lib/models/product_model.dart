class Product {
  final String id;
  final String title;
  final String description;
  final List<String> images;
  final double baseCost;
  final double platformFee;
  final double shippingCost;
  final double sellerProfit;
  final double taxes;
  final String sellerName;
  final String category;
  final String location;
  final bool isVerified;
  final DateTime postedDate;
  final double rating;
  final int reviews;
  final int views;
  final List<Bid> bids; // Product-specific bids
  final bool isAuction;
  final DateTime auctionEndDate;

  Product({
    required this.id,
    required this.title,
    required this.description,
    required this.images,
    required this.baseCost,
    required this.platformFee,
    required this.shippingCost,
    required this.sellerProfit,
    required this.taxes,
    required this.sellerName,
    required this.category,
    required this.location,
    this.isVerified = false,
    required this.postedDate,
    this.rating = 0.0,
    this.reviews = 0,
    this.views = 0,
    this.bids = const [], // Initialize with empty bids
    this.isAuction = false,
    required this.auctionEndDate,
  });

  // Calculate total price
  double get totalPrice {
    return baseCost + platformFee + shippingCost + sellerProfit + taxes;
  }

  // Get current highest bid
  double get currentBid {
    if (bids.isEmpty) return totalPrice;
    return bids.map((bid) => bid.amount).reduce((a, b) => a > b ? a : b);
  }

  // Get top 3 bidders for this product
  List<Bid> get topBidders {
    List<Bid> sortedBids = List.from(bids);
    sortedBids.sort((a, b) => b.amount.compareTo(a.amount));
    return sortedBids.take(3).toList();
  }

  // Get recent bids for this product
  List<Bid> get recentBids {
    List<Bid> sortedBids = List.from(bids);
    sortedBids.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sortedBids.take(5).toList();
  }

  // Add a new bid to this product
  Product addBid(Bid bid) {
    return Product(
      id: id,
      title: title,
      description: description,
      images: images,
      baseCost: baseCost,
      platformFee: platformFee,
      shippingCost: shippingCost,
      sellerProfit: sellerProfit,
      taxes: taxes,
      sellerName: sellerName,
      category: category,
      location: location,
      isVerified: isVerified,
      postedDate: postedDate,
      rating: rating,
      reviews: reviews,
      views: views,
      bids: [...bids, bid], // Add new bid to existing bids
      isAuction: isAuction,
      auctionEndDate: auctionEndDate,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      images: List<String>.from(json['images'] ?? []),
      baseCost: (json['baseCost'] ?? 0).toDouble(),
      platformFee: (json['platformFee'] ?? 0).toDouble(),
      shippingCost: (json['shippingCost'] ?? 0).toDouble(),
      sellerProfit: (json['sellerProfit'] ?? 0).toDouble(),
      taxes: (json['taxes'] ?? 0).toDouble(),
      sellerName: json['sellerName'] ?? '',
      category: json['category'] ?? '',
      location: json['location'] ?? '',
      isVerified: json['isVerified'] ?? false,
      postedDate: DateTime.parse(json['postedDate'] ?? DateTime.now().toIso8601String()),
      rating: (json['rating'] ?? 0).toDouble(),
      reviews: json['reviews'] ?? 0,
      views: json['views'] ?? 0,
      bids: List<Bid>.from((json['bids'] ?? []).map((bid) => Bid.fromJson(bid))),
      isAuction: json['isAuction'] ?? false,
      auctionEndDate: DateTime.parse(json['auctionEndDate'] ?? DateTime.now().add(Duration(days: 7)).toIso8601String()),
    );
  }
}

class Bid {
  final String id;
  final String bidderId;
  final String bidderName;
  final double amount;
  final DateTime timestamp;
  final bool isTopBid;

  Bid({
    required this.id,
    required this.bidderId,
    required this.bidderName,
    required this.amount,
    required this.timestamp,
    this.isTopBid = false,
  });

  factory Bid.fromJson(Map<String, dynamic> json) {
    return Bid(
      id: json['id'] ?? '',
      bidderId: json['bidderId'] ?? '',
      bidderName: json['bidderName'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      timestamp: DateTime.parse(json['timestamp'] ?? DateTime.now().toIso8601String()),
      isTopBid: json['isTopBid'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bidderId': bidderId,
      'bidderName': bidderName,
      'amount': amount,
      'timestamp': timestamp.toIso8601String(),
      'isTopBid': isTopBid,
    };
  }
}