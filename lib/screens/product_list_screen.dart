import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:badges/badges.dart' as badges;
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../services/favorites_service.dart';
import '../services/cloudinary_service.dart';
import '../services/listing_service.dart';
import '../services/chat_service.dart';
import 'product_detail_screen.dart';
import 'login_screen.dart';
import 'my_listings_screen.dart';
import 'create_listing_screen.dart';
import 'favorites_screen.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  String _selectedCategory = 'All';
  String _selectedSort = 'Popular';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _filteredProducts = [];
  List<Map<String, dynamic>> _firebaseProducts = [];
  List<Map<String, dynamic>> _sampleProducts = [];
  bool _showFilters = false;
  bool _isLoading = false;
  double _minPrice = 0;
  double _maxPrice = 100000;
  String _selectedLocation = 'Any';
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ListingService _listingService = ListingService();
  StreamSubscription<QuerySnapshot>? _listingSubscription;

  // Favorites
  Set<String> _favoriteIds = {};

  final List<String> _categories = [
    'All',
    'Electronics',
    'Fashion',
    'Furniture',
    'Sports',
    'Books',
    'Vehicles',
    'Real Estate',
    'Services',
  ];

  final List<String> _sortOptions = [
    'Popular',
    'Newest',
    'Price: Low to High',
    'Price: High to Low',
    'Best Rated',
  ];

  final List<String> _locations = [
    'Any',
    'Mumbai',
    'Delhi',
    'Bangalore',
    'Chennai',
    'Hyderabad',
    'Kolkata',
    'Pune',
  ];

  @override
  void initState() {
    super.initState();
    _loadSampleProducts();
    _loadFavorites();
    _listenToFirebaseListings();
  }

  @override
  void dispose() {
    _listingSubscription?.cancel();
    super.dispose();
  }

  void _listenToFirebaseListings() {
    setState(() {
      _isLoading = true;
    });

    _listingSubscription = _listingService.getActiveListings().listen(
      (snapshot) {
        final newFirebaseProducts = snapshot.docs
            .map((doc) => _mapListingToProduct(doc))
            .toList();

        setState(() {
          _firebaseProducts = newFirebaseProducts;
          _combineAndFilterProducts();
          _isLoading = false;
        });
      },
      onError: (error) {
        print("Error listening to listings: $error");
        setState(() {
          _isLoading = false;
        });
      },
    );
  }

  Map<String, dynamic> _mapListingToProduct(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    String dateStr = 'Just now';
    DateTime createdAt = DateTime.now();

    if (data['createdAt'] != null && data['createdAt'] is Timestamp) {
      createdAt = (data['createdAt'] as Timestamp).toDate();
      final diff = DateTime.now().difference(createdAt);
      if (diff.inDays > 0) {
        dateStr = diff.inDays == 1 ? '1 day ago' : '${diff.inDays} days ago';
      } else if (diff.inHours > 0) {
        dateStr = diff.inHours == 1
            ? '1 hour ago'
            : '${diff.inHours} hours ago';
      } else if (diff.inMinutes > 0) {
        dateStr = diff.inMinutes == 1
            ? '1 min ago'
            : '${diff.inMinutes} mins ago';
      }
    }

    List<dynamic> images = data['images'] ?? [];
    String imageUrl = images.isNotEmpty ? images.first.toString() : '';

    return {
      'id': doc.id,
      'title': data['title'] ?? 'No Title',
      'description': data['description'] ?? '',
      'price': (data['totalPrice'] ?? 0).toDouble(),
      'baseCost': (data['baseCost'] ?? 0).toDouble(),
      'platformFee': (data['platformFee'] ?? 0).toDouble(),
      'shipping': (data['shipping'] ?? 0).toDouble(),
      'profit': (data['profit'] ?? 0).toDouble(),
      'taxes': (data['taxes'] ?? 0).toDouble(),
      'rating': 5.0,
      'reviews': 0,
      'seller': data['userName'] ?? 'Unknown User',
      'sellerId': data['userId'] ?? '',
      'location': data['location'] ?? 'Any',
      'category': data['category'] ?? 'Others',
      'image': imageUrl,
      'allImages': images,
      'isVerified': false,
      'postedDate': dateStr,
      'views': data['views'] ?? 0,
      'createdAt': createdAt,
      'status': data['status'] ?? 'active',
      'soldAt': data['soldAt'] is Timestamp ? (data['soldAt'] as Timestamp).toDate() : null,
    };
  }

  void _combineAndFilterProducts() {
    _products = [..._firebaseProducts, ..._sampleProducts];
    _applyFilters();
  }

  void _loadSampleProducts() {
    final List<Map<String, dynamic>> sampleProducts = [
      // Product 1 - iPhone
      {
        'id': '1',
        'title': 'iPhone 13 Pro Max 256GB',
        'description':
            'Like new condition, 1 year warranty remaining. Space Gray color. Includes original box, charger, and headphones. Battery health at 98%.',
        'price': 85000,
        'baseCost': 75000,
        'platformFee': 500,
        'shipping': 200,
        'profit': 5000,
        'taxes': 1800,
        'rating': 4.8,
        'reviews': 42,
        'seller': 'TechGuru',
        'sellerId': 'seller_techguru',
        'location': 'Mumbai',
        'category': 'Electronics',
        'image':
            'https://images.pexels.com/photos/788946/pexels-photo-788946.jpeg?auto=compress&cs=tinysrgb&w=600',
        'isVerified': true,
        'postedDate': '2 days ago',
        'views': 234,
      },
      // Product 2 - Sofa
      {
        'id': '2',
        'title': 'Premium Leather Sofa Set - 3 Seater',
        'description':
            'Genuine leather sofa in excellent condition. Brown color, perfect for living room. Includes 3 cushions. No scratches or stains.',
        'price': 35000,
        'baseCost': 25000,
        'platformFee': 300,
        'shipping': 1500,
        'profit': 6000,
        'taxes': 2700,
        'rating': 4.5,
        'reviews': 18,
        'seller': 'HomeDecor',
        'sellerId': 'seller_homedecor',
        'location': 'Delhi',
        'category': 'Furniture',
        'image':
            'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': true,
        'postedDate': '1 week ago',
        'views': 156,
      },
      // Product 3 - Bike
      {
        'id': '3',
        'title': 'Mountain Bike 21 Gear - Front Suspension',
        'description':
            'Professional mountain bike, recently serviced. 21 speed gears, front suspension, disc brakes. Perfect for trails and daily commute.',
        'price': 12000,
        'baseCost': 8000,
        'platformFee': 200,
        'shipping': 500,
        'profit': 2500,
        'taxes': 900,
        'rating': 4.7,
        'reviews': 24,
        'seller': 'SportsKing',
        'sellerId': 'seller_sportsking',
        'location': 'Bangalore',
        'category': 'Sports',
        'image':
            'https://images.unsplash.com/photo-1576435728678-68d0fbf94e91?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': false,
        'postedDate': '3 days ago',
        'views': 89,
      },
      // Product 4 - TV
      {
        'id': '4',
        'title': 'Samsung 55" 4K Smart TV - QLED',
        'description':
            '2023 model, wall mount included. 1 year manufacturer warranty. 4K resolution, built-in streaming apps, voice control.',
        'price': 45000,
        'baseCost': 38000,
        'platformFee': 450,
        'shipping': 300,
        'profit': 4000,
        'taxes': 1620,
        'rating': 4.9,
        'reviews': 36,
        'seller': 'ElectroWorld',
        'sellerId': 'seller_electroworld',
        'location': 'Chennai',
        'category': 'Electronics',
        'image':
            'https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': true,
        'postedDate': 'Yesterday',
        'views': 312,
      },
      // Product 5 - Jacket
      {
        'id': '5',
        'title': 'Designer Leather Jacket - Brown',
        'description':
            'Genuine leather jacket, size M. Perfect condition, worn only twice. Brown color with classic design.',
        'price': 8000,
        'baseCost': 5000,
        'platformFee': 100,
        'shipping': 100,
        'profit': 2000,
        'taxes': 720,
        'rating': 4.6,
        'reviews': 15,
        'seller': 'FashionHub',
        'sellerId': 'seller_fashionhub',
        'location': 'Mumbai',
        'category': 'Fashion',
        'image':
            'https://images.unsplash.com/photo-1551028719-00167b16eac5?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': true,
        'postedDate': '5 days ago',
        'views': 67,
      },
      // Product 6 - Headphones
      {
        'id': '6',
        'title': 'Sony WH-1000XM4 Noise Cancelling Headphones',
        'description':
            'Industry-leading noise cancellation, wireless, 30-hour battery life. Like new condition with all accessories.',
        'price': 18000,
        'baseCost': 15000,
        'platformFee': 200,
        'shipping': 100,
        'profit': 2000,
        'taxes': 900,
        'rating': 4.9,
        'reviews': 128,
        'seller': 'AudioHub',
        'sellerId': 'seller_audiohub',
        'location': 'Bangalore',
        'category': 'Electronics',
        'image':
            'https://images.unsplash.com/photo-1618366712010-f4ae9c647dcb?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': true,
        'postedDate': '1 day ago',
        'views': 445,
      },
      // Product 7 - Dining Table
      {
        'id': '7',
        'title': 'Vintage Wooden Dining Table - 6 Seater',
        'description':
            'Solid wood dining table, vintage finish. Seats 6 people comfortably. Some minor scratches add to the vintage charm.',
        'price': 15000,
        'baseCost': 10000,
        'platformFee': 150,
        'shipping': 800,
        'profit': 3000,
        'taxes': 1080,
        'rating': 4.4,
        'reviews': 9,
        'seller': 'VintageFinds',
        'sellerId': 'seller_vintagefinds',
        'location': 'Pune',
        'category': 'Furniture',
        'image':
            'https://images.unsplash.com/photo-1530018607912-eff2daa1bac4?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': false,
        'postedDate': '1 week ago',
        'views': 34,
      },
      // Product 8 - Camera
      {
        'id': '8',
        'title': 'Canon EOS 1500D DSLR Camera Kit',
        'description':
            '18-55mm lens kit, includes bag, extra battery, and 32GB memory card. Great condition, used for only 6 months.',
        'price': 28000,
        'baseCost': 22000,
        'platformFee': 280,
        'shipping': 200,
        'profit': 4000,
        'taxes': 1440,
        'rating': 4.7,
        'reviews': 21,
        'seller': 'PhotoGear',
        'sellerId': 'seller_photogear',
        'location': 'Hyderabad',
        'category': 'Electronics',
        'image':
            'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': true,
        'postedDate': '3 days ago',
        'views': 78,
      },
      // Product 9 - Washing Machine
      {
        'id': '9',
        'title': 'LG 7kg Fully Automatic Washing Machine',
        'description':
            'Front load washing machine, 6 motion technology, steam cleaning. 1 year old, in excellent condition. Energy efficient.',
        'price': 22000,
        'baseCost': 18000,
        'platformFee': 220,
        'shipping': 500,
        'profit': 2500,
        'taxes': 900,
        'rating': 4.6,
        'reviews': 31,
        'seller': 'HomeAppliances',
        'sellerId': 'seller_homeappliances',
        'location': 'Mumbai',
        'category': 'Electronics',
        'image':
            'https://images.pexels.com/photos/5591581/pexels-photo-5591581.jpeg?auto=compress&cs=tinysrgb&w=600',
        'isVerified': true,
        'postedDate': '4 days ago',
        'views': 56,
      },
      // Product 10 - Gaming Laptop
      {
        'id': '10',
        'title': 'ASUS ROG Gaming Laptop - RTX 3060',
        'description':
            '15.6" 144Hz display, Intel i7, 16GB RAM, 1TB SSD, NVIDIA RTX 3060. Used for gaming for 6 months, perfect condition.',
        'price': 95000,
        'baseCost': 82000,
        'platformFee': 950,
        'shipping': 300,
        'profit': 8000,
        'taxes': 2880,
        'rating': 4.9,
        'reviews': 47,
        'seller': 'GamingZone',
        'sellerId': 'seller_gamingzone',
        'location': 'Bangalore',
        'category': 'Electronics',
        'image':
            'https://images.unsplash.com/photo-1603302576837-37561b2e2302?w=600&h=800&fit=crop&auto=format&q=80',
        'isVerified': true,
        'postedDate': '1 day ago',
        'views': 189,
      },
    ];

    for (var i = 0; i < sampleProducts.length; i++) {
      sampleProducts[i]['createdAt'] = DateTime.now().subtract(
        Duration(days: i + 1),
      );
    }

    setState(() {
      _sampleProducts = sampleProducts;
      _combineAndFilterProducts();
    });
  }

  void _loadFavorites() {
    final favoritesService = Provider.of<FavoritesService>(
      context,
      listen: false,
    );
    setState(() {
      _favoriteIds = favoritesService.getFavoriteIds();
    });
  }

  String _getSafeString(
    Map<String, dynamic> map,
    String key, {
    String defaultValue = '',
  }) {
    if (map.containsKey(key) && map[key] != null) {
      return map[key].toString();
    }
    return defaultValue;
  }

  String _getFirstChar(String? text) {
    if (text == null || text.isEmpty) return '?';
    return text[0].toUpperCase();
  }

  void _toggleFavorite(String productId, Map<String, dynamic> product) {
    final authService = Provider.of<AuthService>(context, listen: false);
    final favoritesService = Provider.of<FavoritesService>(
      context,
      listen: false,
    );

    if (!authService.isLoggedIn) {
      _showLoginRequiredForFavorites();
      return;
    }

    setState(() {
      if (_favoriteIds.contains(productId)) {
        favoritesService.removeFavorite(productId);
        _favoriteIds.remove(productId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Removed from favorites'),
            backgroundColor: Colors.grey,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 1),
          ),
        );
      } else {
        favoritesService.addFavorite(product);
        _favoriteIds.add(productId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Added to favorites'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    });
  }

  void _showLoginRequiredForFavorites() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.favorite, color: Colors.red),
            const SizedBox(width: 10),
            Text(
              'Login Required',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text('You need to login first to save favorites.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Login Now'),
          ),
        ],
      ),
    );
  }

  void _applyFilters() {
    final authService = Provider.of<AuthService>(context, listen: false);
    final String currentUserId = authService.userId;

    setState(() {
      _filteredProducts = _products.where((product) {
        bool categoryMatch =
            _selectedCategory == 'All' ||
            _getSafeString(product, 'category') == _selectedCategory;
        bool priceMatch =
            (product['price'] ?? 0) >= _minPrice &&
            (product['price'] ?? 0) <= _maxPrice;
        bool locationMatch =
            _selectedLocation == 'Any' ||
            _getSafeString(product, 'location') == _selectedLocation;
            
        // Filter out sold products older than 24 hours
        bool soldTimeoutMatch = true;
        if (product['status'] == 'sold' && product['soldAt'] != null) {
          final soldAt = product['soldAt'] as DateTime;
          final diff = DateTime.now().difference(soldAt);
          if (diff.inHours >= 24) {
            soldTimeoutMatch = false;
          }
        }

        // Hide products belonging to the current user
        bool isNotMyProduct = true;
        if (currentUserId.isNotEmpty) {
          isNotMyProduct = _getSafeString(product, 'sellerId') != currentUserId;
        }
        
        return categoryMatch && priceMatch && locationMatch && soldTimeoutMatch && isNotMyProduct;
      }).toList();

      // Apply sorting
      switch (_selectedSort) {
        case 'Newest':
          _filteredProducts.sort((a, b) {
            final aTime = a['createdAt'] as DateTime? ?? DateTime(2000);
            final bTime = b['createdAt'] as DateTime? ?? DateTime(2000);
            return bTime.compareTo(aTime);
          });
          break;
        case 'Price: Low to High':
          _filteredProducts.sort(
            (a, b) => (a['price'] ?? 0).compareTo(b['price'] ?? 0),
          );
          break;
        case 'Price: High to Low':
          _filteredProducts.sort(
            (a, b) => (b['price'] ?? 0).compareTo(a['price'] ?? 0),
          );
          break;
        case 'Best Rated':
          _filteredProducts.sort(
            (a, b) => (b['rating'] ?? 0).compareTo(a['rating'] ?? 0),
          );
          break;
        default:
          _filteredProducts.sort(
            (a, b) => (b['reviews'] ?? 0).compareTo(a['reviews'] ?? 0),
          );
      }
    });
    _showFilters = false;
  }

  void _resetFilters() {
    setState(() {
      _selectedCategory = 'All';
      _selectedSort = 'Popular';
      _minPrice = 0;
      _maxPrice = 100000;
      _selectedLocation = 'Any';
      _filteredProducts = _products;
      _showFilters = false;
    });
  }

  void _checkAuthAndNavigate() {
    final authService = Provider.of<AuthService>(context, listen: false);

    if (authService.isLoggedIn) {
      Navigator.pushNamed(context, '/create-listing');
    } else {
      _showLoginRequiredDialog();
    }
  }

  void _showLoginRequiredDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.login, color: Colors.blue),
            const SizedBox(width: 10),
            Text(
              'Login Required',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text('You need to login first to create a listing.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Login Now'),
          ),
        ],
      ),
    );
  }

  void _openMenu() {
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final favoritesService = Provider.of<FavoritesService>(context);
    int favoriteCount = favoritesService.getFavoritesCount();

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.grey[50],
      drawer: _buildDrawer(authService, favoriteCount),
      appBar: _buildAppBar(authService),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _checkAuthAndNavigate,
        backgroundColor: Colors.blue,
        elevation: 4,
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }

  Widget _buildDrawer(AuthService authService, int favoriteCount) {
    return Drawer(
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            _buildDrawerHeader(authService),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildDrawerItem(
                    icon: Icons.home_outlined,
                    title: 'Home',
                    onTap: () => Navigator.pop(context),
                  ),
                  _buildDrawerItem(
                    icon: Icons.shopping_bag_outlined,
                    title: 'My Listings',
                    onTap: () {
                      Navigator.pop(context);
                      if (authService.isLoggedIn) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const MyListingsScreen(),
                          ),
                        );
                      } else {
                        _showLoginRequiredDialog();
                      }
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.add_circle_outline,
                    title: 'Create Listing',
                    onTap: () {
                      Navigator.pop(context);
                      _checkAuthAndNavigate();
                    },
                  ),
                  ListTile(
                    leading: Stack(
                      children: [
                        const Icon(Icons.favorite, color: Colors.red),
                        if (favoriteCount > 0)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              child: Text(
                                '$favoriteCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Row(
                      children: [
                        const Text(
                          'Favorites',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (favoriteCount > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$favoriteCount items',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const FavoritesScreen(),
                        ),
                      );
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.category_outlined,
                    title: 'Categories',
                    onTap: () => Navigator.pop(context),
                  ),
                  const Divider(height: 32),
                  _buildDrawerItem(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/settings');
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.help_outline,
                    title: 'Help & Support',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, '/settings');
                    },
                  ),
                  _buildDrawerItem(
                    icon: Icons.info_outline,
                    title: 'About',
                    onTap: () {
                      Navigator.pop(context);
                      _showAboutDialog();
                    },
                  ),
                  const SizedBox(height: 20),
                  if (!authService.isLoggedIn)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const LoginScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.login),
                        label: const Text('Login / Sign Up'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await authService.logout();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Logged out successfully'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                        icon: const Icon(Icons.logout, color: Colors.red),
                        label: const Text(
                          'Logout',
                          style: TextStyle(color: Colors.red),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader(AuthService authService) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 50, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue, Colors.blue.shade700],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.price_change,
                  color: Colors.blue,
                  size: 30,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'ClearDeal',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (authService.isLoggedIn) ...[
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.white,
                  child: Text(
                    _getFirstChar(authService.userName),
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        authService.userName ?? 'User',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        authService.userEmail ?? '',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                const CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.person_outline, color: Colors.blue),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Guest User',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Sign in for more features',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue[700]),
      title: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  AppBar _buildAppBar(AuthService authService) {
    return AppBar(
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.menu, color: Colors.blue, size: 20),
        ),
        onPressed: _openMenu,
        tooltip: 'Menu',
      ),
      title: Text(
        'ClearDeal',
        style: GoogleFonts.poppins(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 0,
      centerTitle: false,
      actions: [
        // Chat Icon with Unread Badge
        if (authService.isLoggedIn)
          StreamBuilder<QuerySnapshot>(
            stream: Provider.of<ChatService>(
              context,
              listen: false,
            ).getUserConversations(authService.user!.uid),
            builder: (context, snapshot) {
              int totalUnread = 0;
              if (snapshot.hasData) {
                for (var doc in snapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>? ?? {};
                  final unreadMap =
                      data['unreadCounts'] as Map<String, dynamic>? ?? {};
                  final myUnread =
                      unreadMap[authService.user!.uid] as int? ?? 0;
                  totalUnread += myUnread;
                }
              }

              return IconButton(
                icon: badges.Badge(
                  showBadge: totalUnread > 0,
                  badgeContent: Text(
                    totalUnread > 99 ? '99+' : '$totalUnread',
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                  badgeStyle: const badges.BadgeStyle(badgeColor: Colors.red),
                  child: const Icon(
                    Icons.chat_bubble_outline,
                    color: Colors.blue,
                  ),
                ),
                onPressed: () {
                  Navigator.pushNamed(context, '/chats');
                },
              );
            },
          ),

        // System Notification Bell
        if (authService.isLoggedIn)
          StreamBuilder<QuerySnapshot>(
            stream: Provider.of<ChatService>(
              context,
              listen: false,
            ).getNotifications(authService.user!.uid),
            builder: (context, snapshot) {
              int unreadNotifications = 0;
              if (snapshot.hasData) {
                unreadNotifications = snapshot.data!.docs
                    .where((doc) => !(doc.data() as Map<String, dynamic>)['isRead'])
                    .length;
              }
 
              return IconButton(
                icon: badges.Badge(
                  showBadge: unreadNotifications > 0,
                  badgeContent: Text(
                    unreadNotifications > 99 ? '99+' : '$unreadNotifications',
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                  badgeStyle: const badges.BadgeStyle(badgeColor: Colors.red),
                  child: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.blue,
                  ),
                ),
                onPressed: () {
                  Navigator.pushNamed(context, '/notifications');
                },
              );
            },
          )
        else
          IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.blue),
            onPressed: () => _showLoginRequiredDialog(),
          ),
      ],
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        _buildSearchAndFilterBar(),
        if (_showFilters) _buildFiltersSection(),
        _buildProductCountBar(),
        Expanded(
          child: _filteredProducts.isEmpty
              ? _buildEmptyState()
              : _buildProductsGrid(),
        ),
      ],
    );
  }

  Widget _buildSearchAndFilterBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            height: 50,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(25),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search products...',
                hintStyle: TextStyle(color: Colors.grey[600]),
                prefixIcon: Icon(Icons.search, color: Colors.grey[500]),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onTap: () {
                showSearch(
                  context: context,
                  delegate: ProductSearchDelegate(_products),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All', _selectedCategory == 'All'),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'Electronics',
                  _selectedCategory == 'Electronics',
                ),
                const SizedBox(width: 8),
                _buildFilterChip('Fashion', _selectedCategory == 'Fashion'),
                const SizedBox(width: 8),
                _buildFilterChip('Furniture', _selectedCategory == 'Furniture'),
                const SizedBox(width: 8),
                _buildFilterChip('Sports', _selectedCategory == 'Sports'),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('More Filters'),
                  selected: _showFilters,
                  onSelected: (selected) {
                    setState(() => _showFilters = selected);
                  },
                  backgroundColor: Colors.grey[100],
                  selectedColor: Colors.blue[100],
                  labelStyle: TextStyle(
                    color: _showFilters ? Colors.blue : Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                  avatar: const Icon(Icons.filter_list, size: 18),
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: _showFilters ? Colors.blue : Colors.grey[300]!,
                      width: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltersSection() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filters',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text('Category', style: TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _categories.map((category) {
              return FilterChip(
                label: Text(category),
                selected: _selectedCategory == category,
                onSelected: (selected) {
                  setState(() => _selectedCategory = category);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Price Range: ₹${_minPrice.toInt()} - ₹${_maxPrice.toInt()}',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          RangeSlider(
            values: RangeValues(_minPrice, _maxPrice),
            min: 0,
            max: 100000,
            divisions: 20,
            labels: RangeLabels(
              '₹${_minPrice.toInt()}',
              '₹${_maxPrice.toInt()}',
            ),
            onChanged: (values) {
              setState(() {
                _minPrice = values.start;
                _maxPrice = values.end;
              });
            },
          ),
          const SizedBox(height: 16),
          const Text('Location', style: TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _locations.map((location) {
              return FilterChip(
                label: Text(location),
                selected: _selectedLocation == location,
                onSelected: (selected) {
                  setState(() => _selectedLocation = location);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text('Sort By', style: TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sortOptions.map((option) {
              return FilterChip(
                label: Text(option),
                selected: _selectedSort == option,
                onSelected: (selected) {
                  setState(() => _selectedSort = option);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _resetFilters,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    side: const BorderSide(color: Colors.grey),
                  ),
                  child: const Text('Reset All'),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _applyFilters,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: const Text('Save Filters'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProductCountBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${_filteredProducts.length} Products Found',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          TextButton(
            onPressed: () {
              setState(() => _showFilters = !_showFilters);
            },
            child: Row(
              children: [
                const Icon(Icons.sort, size: 18),
                const SizedBox(width: 4),
                Text('Sort: $_selectedSort'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'No products found',
            style: TextStyle(fontSize: 18, color: Colors.grey[500]),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your filters',
            style: TextStyle(color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.65,
      ),
      itemCount: _filteredProducts.length,
      itemBuilder: (context, index) {
        final product = _filteredProducts[index];
        return _buildProductCard(product);
      },
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final isFavorite = _favoriteIds.contains(product['id']);

    final String seller = _getSafeString(
      product,
      'seller',
      defaultValue: 'Seller',
    );
    final String title = _getSafeString(
      product,
      'title',
      defaultValue: 'Product',
    );
    final double price = (product['price'] ?? 0).toDouble();
    final double rating = (product['rating'] ?? 0).toDouble();
    final String location = _getSafeString(
      product,
      'location',
      defaultValue: 'Unknown',
    );
    final String image = _getSafeString(product, 'image');
    final bool isVerified = product['isVerified'] ?? false;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProductDetailScreen(product: product),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      color: Colors.grey[100],
                      child: image.isNotEmpty
                          ? _buildProductImage(image)
                          : Container(
                              color: Colors.grey[200],
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.image_not_supported,
                                    size: 40,
                                    color: Colors.grey[400],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No image',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    if (isVerified)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified,
                                size: 12,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Verified',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => _toggleFavorite(product['id'], product),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            size: 18,
                            color: isFavorite ? Colors.red : Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                    if (product['status'] == 'sold')
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withOpacity(0.3),
                          child: Center(
                            child: Transform.rotate(
                              angle: -0.2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Text(
                                  'SOLD',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.1, // Reduced line height
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2), // Reduced from 4
                      Text(
                        '₹${price.toStringAsFixed(0)}',
                        style: GoogleFonts.poppins(
                          fontSize: 15, // Slightly smaller
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade700,
                        ),
                      ),
                      const SizedBox(height: 2), // Reduced from 4
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4, // Reduced from 6
                          vertical: 1, // Reduced from 2
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.blue[200]!, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.visibility,
                              size: 10,
                              color: Colors.blue[700],
                            ),
                            const SizedBox(width: 2), // Reduced from 4
                            Text(
                              'Transparent Price',
                              style: TextStyle(
                                fontSize: 8,
                                color: Colors.blue[700],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4), // Reduced from 6
                      Flexible(
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 8,
                              backgroundColor: Colors.blue[100],
                              child: Text(
                                _getFirstChar(seller),
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue[800],
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                seller,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey[700],
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            Row(
                              children: [
                                Icon(
                                  Icons.star,
                                  size: 10, // Reduced from 12
                                  color: Colors.amber[600],
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 0), // Reduced from 2
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 10,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              location,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage(String imageUrl) {
    try {
      final cloudinaryService = Provider.of<CloudinaryService>(
        context,
        listen: false,
      );

      // If Cloudinary not initialized, use regular network image
      if (!cloudinaryService.isInitialized) {
        return Image.network(
          imageUrl,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) => Container(
            color: Colors.grey[300],
            child: const Center(
              child: Icon(Icons.broken_image, color: Colors.grey),
            ),
          ),
        );
      }

      // Try to use optimized image
      final publicId = cloudinaryService.extractPublicId(imageUrl);
      if (publicId != null) {
        final optimizedUrl = cloudinaryService.getOptimizedImageUrl(publicId);
        return Image.network(
          optimizedUrl,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) => Image.network(
            imageUrl, // Fallback to original
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => Container(
              color: Colors.grey[300],
              child: const Center(
                child: Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
          ),
        );
      }

      // Fallback to original
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => Container(
          color: Colors.grey[300],
          child: const Center(
            child: Icon(Icons.broken_image, color: Colors.grey),
          ),
        ),
      );
    } catch (e) {
      // Ultimate fallback
      return Container(
        color: Colors.grey[300],
        child: const Center(
          child: Icon(Icons.broken_image, color: Colors.grey),
        ),
      );
    }
  }

  Widget _buildFilterChip(String label, bool selected) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (selected) {
        setState(() => _selectedCategory = label);
        _applyFilters();
      },
      backgroundColor: Colors.grey[100],
      selectedColor: Colors.blue[100],
      labelStyle: TextStyle(
        color: selected ? Colors.blue : Colors.grey[700],
        fontWeight: FontWeight.w500,
      ),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? Colors.blue : Colors.grey[300]!,
          width: 1,
        ),
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('About ClearDeal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.price_change,
                size: 50,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'ClearDeal',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Version 1.0.0', style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 16),
            const Text(
              'A transparent marketplace platform where you can buy and sell with complete price transparency.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class ProductSearchDelegate extends SearchDelegate {
  final List<Map<String, dynamic>> products;

  ProductSearchDelegate(this.products);

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    final results = products.where((product) {
      final title = product['title']?.toString().toLowerCase() ?? '';
      final description =
          product['description']?.toString().toLowerCase() ?? '';
      final category = product['category']?.toString().toLowerCase() ?? '';
      final queryLower = query.toLowerCase();

      return title.contains(queryLower) ||
          description.contains(queryLower) ||
          category.contains(queryLower);
    }).toList();

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final product = results[index];
        final image = product['image']?.toString() ?? '';
        final title = product['title']?.toString() ?? 'Product';
        final price = product['price'] ?? 0;
        final location = product['location']?.toString() ?? 'Unknown';

        return ListTile(
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: Colors.grey[200],
            backgroundImage: image.isNotEmpty ? NetworkImage(image) : null,
            child: image.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.image_not_supported,
                      size: 24,
                      color: Colors.grey,
                    ),
                  )
                : null,
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text('₹$price • $location'),
          onTap: () {
            close(context, product);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProductDetailScreen(product: product),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    final suggestions = query.isEmpty
        ? []
        : products.where((product) {
            final title = product['title']?.toString().toLowerCase() ?? '';
            final description =
                product['description']?.toString().toLowerCase() ?? '';
            final queryLower = query.toLowerCase();

            return title.contains(queryLower) ||
                description.contains(queryLower);
          }).toList();

    return ListView.builder(
      itemCount: suggestions.length,
      itemBuilder: (context, index) {
        final product = suggestions[index];
        final image = product['image']?.toString() ?? '';
        final title = product['title']?.toString() ?? 'Product';
        final price = product['price'] ?? 0;
        final location = product['location']?.toString() ?? 'Unknown';

        return ListTile(
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: Colors.grey[200],
            backgroundImage: image.isNotEmpty ? NetworkImage(image) : null,
            child: image.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.image_not_supported,
                      size: 24,
                      color: Colors.grey,
                    ),
                  )
                : null,
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text('₹$price • $location'),
          onTap: () {
            query = title;
            showResults(context);
          },
        );
      },
    );
  }
}
