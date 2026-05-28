import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/chat_service.dart';
import '../services/auth_service.dart';
import '../services/cloudinary_service.dart';
import 'payment_screen.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String otherUserId;
  final String otherUserName;
  final String productTitle;
  final String productImage;
  final double initialPrice;
  final String sellerId;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherUserId,
    required this.otherUserName,
    required this.productTitle,
    required this.productImage,
    required this.initialPrice,
    required this.sellerId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  double _currentPrice = 0;
  String _conversationStatus = 'active';
  double? _agreedPrice;
  List<Map<String, dynamic>> _priceHistory = [];
  String _productStatus = 'active';

  final List<String> _initialBuyerSuggestions = [
    'Is it still available?',
    'What is the final price?',
    'Can I see more photos?',
    'Is the price negotiable?',
    'Where is the location?',
  ];

  final List<String> _negotiationBuyerSuggestions = [
    'Can you reduce the price',
    'have any price issuse',
    'What is your best price?',
    'Is there any discount?',
  ];

  final List<String> _priceInquirySellerSuggestions = [
    'How much want this product',
    'Tell the price',
    'What is your budget?',
    'Make me an offer',
  ];

  final List<String> _initialSellerSuggestions = [
    'Yes, it is available.',
    'I can meet you today.',
    'The price is fixed.',
    'It is in great condition.',
  ];

  List<String> _getSuggestions(List<QueryDocumentSnapshot> messages) {
    if (messages.isEmpty) {
      return isSeller ? [] : _initialBuyerSuggestions;
    }

    final lastMessage = messages.last.data() as Map<String, dynamic>;
    final lastSenderId = lastMessage['senderId'];
    final lastMessageType = lastMessage['type'];
    final lastMessageText = (lastMessage['message'] ?? '')
        .toString()
        .toLowerCase();

    final authService = Provider.of<AuthService>(context, listen: false);
    final myId = authService.userId;

    if (lastMessageType == 'price_proposal' || _conversationStatus != 'active')
      return [];

    if (isSeller) {
      // I am the seller
      if (lastSenderId != myId) {
        // Last message was from Buyer
        // If buyer asked about price issue/reduction, show specific seller suggestions
        if (lastMessageText.contains('price') ||
            lastMessageText.contains('reduce')) {
          return _priceInquirySellerSuggestions;
        }
        return _initialSellerSuggestions;
      }
      return [];
    } else {
      // I am the buyer
      if (lastSenderId == myId) {
        // Last message was from me (Buyer)
        return _negotiationBuyerSuggestions;
      } else {
        // Last message was from Seller
        if (lastMessageText.contains('tell the price') ||
            lastMessageText.contains('how much')) {
          return ['I need it for ₹'];
        }
        return ['Can you go lower?', 'Is the price final?'];
      }
    }
  }

  bool get isSeller {
    final authService = Provider.of<AuthService>(context, listen: false);
    return authService.userId == widget.sellerId;
  }

  @override
  void initState() {
    super.initState();
    _currentPrice = widget.initialPrice;
    _loadConversationDetails();
    _messageController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final text = _messageController.text;
    if (isSeller || _conversationStatus != 'active') return;

    // Check if they are typing a number but missed the rupee symbol
    final numberMatch = RegExp(
      r'^(\d{1,}(?:,\d{3})*(?:\.\d{1,2})?)$',
    ).firstMatch(text.trim());

    if (numberMatch != null) {
      final rawDigits = numberMatch
          .group(1)!
          .replaceAll(',', '')
          .replaceAll('.', '');
      final maxDigits = widget.initialPrice.toStringAsFixed(0).length;

      // Only auto-format if the digits don't exceed the asking price digits
      if (rawDigits.length == maxDigits) {
        final formattedText = '₹ ${numberMatch.group(1)}';

        _messageController.value = TextEditingValue(
          text: formattedText,
          selection: TextSelection.collapsed(offset: formattedText.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _messageController.removeListener(_onTextChanged);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadConversationDetails() async {
    final chatService = Provider.of<ChatService>(context, listen: false);
    final authService = Provider.of<AuthService>(context, listen: false);

    try {
      final convDoc = await chatService.getConversation(widget.conversationId);

      if (convDoc.exists) {
        final data = convDoc.data() as Map<String, dynamic>;
        setState(() {
          _currentPrice =
              data['currentPrice']?.toDouble() ?? widget.initialPrice;
          _conversationStatus = data['status'] ?? 'active';
          _agreedPrice = data['agreedPrice']?.toDouble();
          _priceHistory = List<Map<String, dynamic>>.from(
            data['priceHistory'] ?? [],
          );
        });

        // Also fetch product status
        final productDoc = await FirebaseFirestore.instance
            .collection('listings')
            .doc(data['productId'])
            .get();
        if (productDoc.exists) {
          setState(() {
            _productStatus = productDoc.data()?['status'] ?? 'active';
          });
        }

        // Reset unread counts when user opens chat
        await chatService.resetUnreadCount(
          widget.conversationId,
          authService.userId,
        );

        // Listen for new messages to show notifications
        _setupMessageListener();
      }
    } catch (e) {
      print('Error loading conversation: $e');
    }
  }

  void _setupMessageListener() {
    final chatService = Provider.of<ChatService>(context, listen: false);
    final authService = Provider.of<AuthService>(context, listen: false);

    chatService.getMessages(widget.conversationId).listen((snapshot) {
      if (snapshot.docs.isNotEmpty) {
        final lastMessage = snapshot.docs.last.data() as Map<String, dynamic>;
        final senderId = lastMessage['senderId'];
        final timestamp = lastMessage['timestamp'] as Timestamp?;

        // Only show notification if it's a new message from the other user
        // and it was sent after the screen was opened
        if (senderId != authService.userId && timestamp != null) {
          final messageTime = timestamp.toDate();
          if (messageTime.isAfter(
            DateTime.now().subtract(const Duration(seconds: 2)),
          )) {
            _showInAppNotification(
              lastMessage['senderName'] ?? 'New Message',
              lastMessage['message'] ?? 'You have a new message',
            );
          }
        }
      }
    });
  }

  void _showInAppNotification(String title, String message) {
    if (!mounted) return;

    // Using a SnackBar as a simple in-app notification pop
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.blue[800],
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).size.height - 150,
          left: 10,
          right: 10,
        ),
      ),
    );
  }

  Future<void> _pickAndSendImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (image != null) {
      final chatService = Provider.of<ChatService>(context, listen: false);
      final cloudinaryService = Provider.of<CloudinaryService>(
        context,
        listen: false,
      );
      final authService = Provider.of<AuthService>(context, listen: false);

      // Show loading
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Uploading image...'),
          duration: Duration(seconds: 2),
        ),
      );

      try {
        final imageUrl = await cloudinaryService.uploadImage(image);
        if (imageUrl != null) {
          await chatService.sendMessage(
            conversationId: widget.conversationId,
            senderId: authService.userId,
            senderName: authService.userName ?? 'User',
            message: '📷 Sent a photo',
            imageUrl: imageUrl,
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

  Future<void> _sendMessage() async {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty) return;

    final authService = Provider.of<AuthService>(context, listen: false);
    final chatService = Provider.of<ChatService>(context, listen: false);

    // Auto-detect if message is a price proposal
    // Matches if the entire message is a number (e.g. "5000")
    final exactPriceRegex = RegExp(
      r"^[\s\x22\'\₹]*(\d{1,}(?:,\d{3})*(?:\.\d{1,2})?)[\s\x22\']*$",
    );
    // Matches any number inside a sentence (e.g. "I can offer ₹5000" or "i need this product i 200")
    final inlinePriceRegex = RegExp(
      r"(?:₹\s*)?\b(\d{1,}(?:,\d{3})*(?:\.\d{1,2})?)\b",
    );

    final isActive = _conversationStatus == 'active';
    double? proposedPrice;

    if (isActive) {
      // First check if the entire message is just a number
      var match = exactPriceRegex.firstMatch(messageText);
      // If not, check if there's an explicit ₹ amount in the sentence
      match ??= inlinePriceRegex.firstMatch(messageText);

      if (match != null) {
        // Clean the number string (remove commas) before parsing
        final cleanNumberStr = match.group(1)!.replaceAll(',', '');
        final decimalIndex = cleanNumberStr.indexOf('.');
        final rawIntegerLength = decimalIndex == -1
            ? cleanNumberStr.length
            : decimalIndex;
        final maxDigits = widget.initialPrice.toStringAsFixed(0).length;

        // More flexible digit guard: Allow +/- 1 digit from original (e.g. 900 for 1000)
        if (rawIntegerLength >= maxDigits - 1 &&
            rawIntegerLength <= maxDigits + 1) {
          proposedPrice = double.tryParse(cleanNumberStr);

          // Seller specific constraint: If seller, price shouldn't be absurdly low
          // User example: "₹4300, ₹4400 and above. but not less" for a 4500 product
          if (isSeller &&
              proposedPrice != null &&
              proposedPrice < widget.initialPrice * 0.5) {
            proposedPrice = null; // Ignore if too low for a seller counter
          }
        }
      }
    }

    try {
      await chatService.sendMessage(
        conversationId: widget.conversationId,
        senderId: authService.userId,
        senderName: authService.userName,
        message: messageText,
        proposedPrice: proposedPrice,
      );

      _messageController.clear();
      setState(() {
        var suggestedOffer;
      });
      _scrollToBottom();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error sending message: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showAcceptPriceDialog(double price) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Accept Offer?'),
        content: Text(
          'Do you want to accept the offer of ₹${_formatPrice(price)}?\n\nThis will become the new agreed price.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final authService = Provider.of<AuthService>(
                context,
                listen: false,
              );
              final chatService = Provider.of<ChatService>(
                context,
                listen: false,
              );

              try {
                await chatService.acceptPrice(
                  conversationId: widget.conversationId,
                  acceptedPrice: price,
                  acceptedBy: authService.userId,
                );

                setState(() {
                  _conversationStatus = 'price_agreed';
                  _agreedPrice = price;
                });

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Offer accepted successfully!'),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error accepting offer: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Accept Offer'),
          ),
        ],
      ),
    );
  }

  void _showDeclinePriceDialog(double price) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Decline Offer?'),
        content: Text(
          'Do you want to decline the offer of ₹${_formatPrice(price)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final authService = Provider.of<AuthService>(
                context,
                listen: false,
              );
              final chatService = Provider.of<ChatService>(
                context,
                listen: false,
              );

              try {
                await chatService.declinePrice(
                  conversationId: widget.conversationId,
                  declinedPrice: price,
                  declinedBy: authService.userId,
                );

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Offer declined.'),
                    backgroundColor: Colors.orange,
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error declining offer: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 0) {
      return DateFormat('MMM d, h:mm a').format(date);
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  String _formatPrice(double price) {
    // Format using the Indian Numbering System
    final formatter = NumberFormat.decimalPattern('en_IN');
    return formatter.format(price);
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final chatService = Provider.of<ChatService>(context);
    final bool canProposePrice = !isSeller && _conversationStatus == 'active';
    final bool priceAgreed = _conversationStatus == 'price_agreed';

    return Scaffold(
      appBar: AppBar(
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
            child: const Icon(Icons.arrow_back, color: Colors.blue, size: 20),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.otherUserName,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            Text(
              widget.productTitle,
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
        actions: [
          if (priceAgreed && _agreedPrice != null)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    '₹${_formatPrice(_agreedPrice!)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          StreamBuilder<DocumentSnapshot>(
            stream: chatService
                .getConversation(widget.conversationId)
                .asStream(),
            builder: (context, snapshot) {
              final data = snapshot.data?.data() as Map<String, dynamic>?;
              final blockedBy = List<String>.from(data?['blockedBy'] ?? []);
              final isMeBlocking = blockedBy.contains(authService.userId);
              final isTargetBlocking =
                  blockedBy.length > (isMeBlocking ? 1 : 0);

              return PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'block') {
                    if (isMeBlocking) {
                      await chatService.unblockUser(
                        widget.conversationId,
                        authService.userId,
                      );
                    } else {
                      _showBlockConfirmation(
                        context,
                        chatService,
                        authService.userId,
                      );
                    }
                  } else if (value == 'report') {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Report submitted.')),
                    );
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'block',
                    child: Row(
                      children: [
                        Icon(isMeBlocking ? Icons.undo : Icons.block, size: 20),
                        const SizedBox(width: 8),
                        Text(isMeBlocking ? 'Unblock User' : 'Block User'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'report',
                    child: Row(
                      children: [
                        Icon(Icons.report, size: 20),
                        SizedBox(width: 8),
                        Text('Report User'),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('conversations')
            .doc(widget.conversationId)
            .snapshots(),
        builder: (context, convSnapshot) {
          final convData = convSnapshot.data?.data() as Map<String, dynamic>?;
          final blockedBy = List<String>.from(convData?['blockedBy'] ?? []);
          final isBlocked = blockedBy.isNotEmpty;
          final isMeBlocking = blockedBy.contains(authService.userId);

          return Column(
            children: [
              if (isBlocked)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  color: Colors.red[50],
                  child: Text(
                    isMeBlocking
                        ? 'You have blocked this user'
                        : 'This conversation is blocked',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.red[700],
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              // Price Info Bar
              Container(
                padding: const EdgeInsets.all(12),
                color: priceAgreed ? Colors.green[50] : Colors.blue[50],
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: priceAgreed ? Colors.green : Colors.blue,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        priceAgreed ? Icons.check : Icons.price_change,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _conversationStatus == 'payment_completed'
                                ? 'Deal Finalized'
                                : (priceAgreed
                                      ? 'Offer Accepted!'
                                      : 'Asking Price'),
                            style: TextStyle(
                              fontSize: 12,
                              color: _conversationStatus == 'payment_completed'
                                  ? Colors.green[700]
                                  : (priceAgreed
                                        ? Colors.green[700]
                                        : Colors.blue[700]),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '₹${_formatPrice(_currentPrice)}',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: priceAgreed
                                  ? Colors.green[800]
                                  : Colors.blue[800],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Messages
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: chatService.getMessages(widget.conversationId),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 48,
                            ),
                            const SizedBox(height: 16),
                            Text('Error: ${snapshot.error}'),
                          ],
                        ),
                      );
                    }

                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.blue),
                      );
                    }

                    final messages = snapshot.data!.docs;

                    // Only auto-scroll to bottom if user is already near bottom
                    // or if it's the very first time messages are loaded
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (_scrollController.hasClients) {
                        final position = _scrollController.position;
                        final isAtBottom =
                            position.pixels >= position.maxScrollExtent - 100;

                        if (isAtBottom || messages.length <= 1) {
                          _scrollToBottom();
                        }
                      }
                    });

                    if (messages.isEmpty) {
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _buildAssistantBubble(
                            "Hi! I am your ClearDeal smart assistant. 😊",
                          ),
                          _buildAssistantBubble(
                            "I see you wanted to inquire about \"${widget.productTitle}\".",
                          ),
                          _buildAssistantBubble(
                            "Please choose what you would like to do below or type your message.",
                          ),
                        ],
                      );
                    }

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final messageData =
                            messages[index].data() as Map<String, dynamic>;
                        final isMe =
                            messageData['senderId'] == authService.userId;
                        final isPriceProposal =
                            messageData['type'] == 'price_proposal';
                        final proposedPrice = messageData['proposedPrice']
                            ?.toDouble();

                        if (isPriceProposal && proposedPrice != null && !isMe) {
                          return _buildPriceProposalBubble(
                            message: messageData,
                            proposedPrice: proposedPrice,
                            onAccept: () =>
                                _showAcceptPriceDialog(proposedPrice),
                            onDecline: () =>
                                _showDeclinePriceDialog(proposedPrice),
                            canRespond:
                                isSeller && _conversationStatus == 'active',
                          );
                        } else {
                          return _buildMessageBubble(
                            message: messageData,
                            isMe: isMe,
                            isPriceProposal: isPriceProposal,
                          );
                        }
                      },
                    );
                  },
                ),
              ),

              // Suggestion UI
              if (!priceAgreed && _productStatus != 'sold')
                StreamBuilder<QuerySnapshot>(
                  stream: chatService.getMessages(widget.conversationId),
                  builder: (context, snapshot) {
                    final suggestions = snapshot.hasData
                        ? _getSuggestions(snapshot.data!.docs)
                        : (isSeller ? [] : _initialBuyerSuggestions);

                    if (suggestions.isEmpty) return const SizedBox.shrink();

                    return Container(
                      height: 50,
                      margin: const EdgeInsets.only(bottom: 4),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: suggestions.length,
                        itemBuilder: (context, index) {
                          final suggestion = suggestions[index];
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              label: Text(
                                suggestion,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.blue[700],
                                ),
                              ),
                              backgroundColor: Colors.blue[50],
                              side: BorderSide(color: Colors.blue[100]!),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              onPressed: () {
                                if (suggestion.contains('₹')) {
                                  _messageController.text = suggestion;
                                  _messageController.selection =
                                      TextSelection.fromPosition(
                                        TextPosition(offset: suggestion.length),
                                      );
                                } else {
                                  _messageController.text = suggestion;
                                  _sendMessage();
                                }
                              },
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),

              // Message Input Area
              if (!priceAgreed &&
                  _conversationStatus == 'active' &&
                  _productStatus != 'sold')
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.camera_alt, color: Colors.blue),
                        onPressed: _pickAndSendImage,
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                          child: TextField(
                            controller: _messageController,
                            enabled: !isBlocked,
                            decoration: InputDecoration(
                              hintText: isBlocked
                                  ? 'Chat is disabled'
                                  : 'Type a message...',
                              border: InputBorder.none,
                              hintStyle: TextStyle(color: Colors.grey[500]),
                            ),
                            maxLines: null,
                            onSubmitted: isBlocked
                                ? null
                                : (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: isBlocked ? Colors.grey : Colors.blue,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.send, color: Colors.white),
                          onPressed: isBlocked ? null : () => _sendMessage(),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_productStatus == 'sold' &&
                  _conversationStatus != 'payment_completed')
                Container(
                  padding: const EdgeInsets.all(20),
                  width: double.infinity,
                  color: Colors.grey[100],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock, color: Colors.grey[400], size: 32),
                      const SizedBox(height: 8),
                      Text(
                        'This product has been sold.',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Chat and calls are no longer available.',
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      ),
                    ],
                  ),
                )
              else if (priceAgreed && !isSeller && _productStatus != 'sold')
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: isBlocked
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => PaymentScreen(
                                    conversationId: widget.conversationId,
                                    productTitle: widget.productTitle,
                                    amount: _agreedPrice ?? _currentPrice,
                                    buyerId: authService.userId,
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.payment, color: Colors.white),
                      label: Text(
                        'Buy with Payment Gateway',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isBlocked
                            ? Colors.grey
                            : Colors.blue[600],
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                )
              else if (_conversationStatus == 'payment_completed')
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    border: Border(top: BorderSide(color: Colors.green[100]!)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.verified, color: Colors.green),
                          const SizedBox(width: 8),
                          Text(
                            'Payment completed - deal finalized',
                            style: TextStyle(
                              color: Colors.green[700],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: isBlocked ? null : _showCallDialog,
                          icon: const Icon(Icons.call),
                          label: const Text('Call Seller'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isBlocked
                                ? Colors.grey
                                : Colors.green,
                            foregroundColor: Colors.white,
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
          );
        },
      ),
    );
  }

  Widget _buildMessageBubble({
    required Map<String, dynamic> message,
    required bool isMe,
    required bool isPriceProposal,
  }) {
    final isMessageFromSeller = message['senderId'] == widget.sellerId;
    final role = isMessageFromSeller ? 'Seller' : 'Buyer';
    final primaryColor = isMessageFromSeller ? Colors.green : Colors.blue;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isMe)
            CircleAvatar(
              radius: 16,
              backgroundColor: isMessageFromSeller
                  ? Colors.green[100]
                  : Colors.blue[100],
              child: Text(
                (message['senderName'] ?? '?')[0].toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isMessageFromSeller
                      ? Colors.green[700]
                      : Colors.blue[700],
                ),
              ),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isPriceProposal
                    ? Colors.amber[50]
                    : (isMe ? primaryColor : Colors.grey[200]),
                borderRadius: BorderRadius.circular(16),
                border: isPriceProposal
                    ? Border.all(color: Colors.amber[200]!, width: 2)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMe && !isPriceProposal)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          message['senderName'] ?? 'User',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isMessageFromSeller
                                ? Colors.green[700]
                                : Colors.blue[700],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isMessageFromSeller
                                ? Colors.green[100]
                                : Colors.blue[100],
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            role,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: isMessageFromSeller
                                  ? Colors.green[800]
                                  : Colors.blue[800],
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (isPriceProposal) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.attach_money,
                          size: 16,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Price Proposal',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber[800],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₹${message['proposedPrice'] != null ? _formatPrice(message['proposedPrice'].toDouble()) : '0'}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    if (message['type'] == 'image' &&
                        message['imageUrl'] != null)
                      GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) => Dialog(
                              child: Image.network(message['imageUrl']),
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: message['imageUrl'],
                            width: 200,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const Center(
                              child: CircularProgressIndicator(),
                            ),
                            errorWidget: (context, url, error) =>
                                const Icon(Icons.error),
                          ),
                        ),
                      )
                    else
                      Text(
                        message['message'] ?? '',
                        style: TextStyle(
                          color: isMe ? Colors.white : Colors.black87,
                        ),
                      ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    _formatTime(message['timestamp']),
                    style: TextStyle(
                      fontSize: 10,
                      color: isMe ? Colors.white70 : Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceProposalBubble({
    required Map<String, dynamic> message,
    required double proposedPrice,
    required VoidCallback onAccept,
    required VoidCallback onDecline,
    required bool canRespond,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.amber[100],
            child: const Icon(
              Icons.attach_money,
              size: 16,
              color: Colors.amber,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber[50],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber[200]!, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '💰 Price Proposal',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '₹${proposedPrice.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'from ${message['senderName'] ?? 'User'}',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  if (canRespond) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onDecline,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                              minimumSize: const Size(0, 40),
                            ),
                            child: const Text('Decline'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: onAccept,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 40),
                            ),
                            child: const Text('Accept'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    _formatTime(message['timestamp']),
                    style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteMessageDialog(String messageId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Message?'),
        content: const Text('Are you sure you want to unsend this message?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final chatService = Provider.of<ChatService>(
                context,
                listen: false,
              );
              try {
                await chatService.deleteMessage(
                  widget.conversationId,
                  messageId,
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Message deleted')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showCallDialog() async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final sellerDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.sellerId)
          .get();

      Navigator.pop(context); // Close loading

      final phone = sellerDoc.data()?['phone'] ?? 'Number not provided';

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Call Seller'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.call, size: 48, color: Colors.green),
              const SizedBox(height: 16),
              const Text('You can contact the seller at:'),
              const SizedBox(height: 8),
              Text(
                phone,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () {
                // In a real app, use url_launcher: launchUrlString('tel:$phone');
                Navigator.pop(context);
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Dialing $phone...')));
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Call'),
            ),
          ],
        ),
      );
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error fetching contact: $e')));
    }
  }

  void _showBlockConfirmation(
    BuildContext context,
    ChatService chatService,
    String userId,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Block User?'),
        content: const Text(
          'Are you sure you want to block this user? You will not be able to send or receive messages in this conversation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await chatService.blockUser(widget.conversationId, userId);
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('User blocked.')));
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Block'),
          ),
        ],
      ),
    );
  }

  Widget _buildAssistantBubble(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontSize: 14,
            color: Colors.black87,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
