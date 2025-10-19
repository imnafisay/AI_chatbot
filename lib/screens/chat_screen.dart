import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/database_service.dart';
import '../services/llm_service.dart';
import '../models/message_model.dart';
import '../models/chat_session_model.dart';
import '../widgets/message_bubble.dart';
import '../providers/theme_provider.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({Key? key}) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  
  List<Message> _messages = [];
  List<ChatSession> _chatSessions = [];
  int? _currentSessionId;
  bool _isLoading = false;
  String _streamingText = '';

  // Slide-in for messages (right←user, left←assistant) when switching sessions
  int _animRun = 0;

  // NEW: Slide-in for Chat History rows when creating a new chat
  int _historyAnimRun = 0;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _loadChatSessions();
    if (_chatSessions.isEmpty) {
      await _createNewChat();
    } else {
      _currentSessionId = _chatSessions.first.id;
      await _loadMessages();
    }
  }

  Future<void> _loadChatSessions() async {
    final dbService = context.read<DatabaseService>();
    final sessions = await dbService.getAllChatSessions();
    setState(() {
      _chatSessions = sessions;
    });
  }

  Future<void> _loadMessages() async {
    if (_currentSessionId == null) return;
    final dbService = context.read<DatabaseService>();
    final messages = await dbService.getMessagesForSession(_currentSessionId!);
    setState(() {
      _messages = messages;
    });
    _scrollToBottom();
  }

  String _generateChatTitle(String firstMessage) {
    if (firstMessage.length <= 30) return firstMessage;
    return '${firstMessage.substring(0, 30)}...';
  }

  Future<void> _createNewChat() async {
    final dbService = context.read<DatabaseService>();
    final sessionId = await dbService.createChatSession('New Chat');
    setState(() {
      _currentSessionId = sessionId;
      _messages.clear();
    });
    await _loadChatSessions();

    // NEW: animate history list items left -> right
    setState(() => _historyAnimRun++);
  }

  Future<void> _switchToSession(int sessionId) async {
    setState(() {
      _currentSessionId = sessionId;
    });
    await _loadMessages();

    // Re-run message entrance animation on switch
    setState(() {
      _animRun++;
    });

    Navigator.pop(context);
  }

  Future<void> _deleteSession(int sessionId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Chat'),
        content: const Text('Are you sure you want to delete this chat?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final dbService = context.read<DatabaseService>();
      await dbService.deleteChatSession(sessionId);
      await _loadChatSessions();
      
      if (_currentSessionId == sessionId) {
        if (_chatSessions.isEmpty) {
          await _createNewChat();
        } else {
          _currentSessionId = _chatSessions.first.id;
          await _loadMessages();
          setState(() => _animRun++); // re-animate messages after auto-switch
        }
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
    if (_controller.text.trim().isEmpty || _currentSessionId == null) return;

    final userMessage = _controller.text.trim();
    _controller.clear();

    final dbService = context.read<DatabaseService>();
    final llmService = context.read<LLMService>();

    // Add user message
    final userMsg = Message(text: userMessage, isUser: true);
    await dbService.saveMessage(userMsg, _currentSessionId!);
    
    setState(() {
      _messages.add(userMsg);
      _isLoading = true;
      _streamingText = '';
    });
    _scrollToBottom();

    // Update session title if first message
    if (_messages.length == 1) {
      final title = _generateChatTitle(userMessage);
      await dbService.updateChatSession(_currentSessionId!, title);
      await _loadChatSessions();
    }

    // Get context for LLM
    final contextMessages = await dbService.getContextMessages(_currentSessionId!);
    
    // Stream AI response word by word
    try {
      await for (String word in llmService.sendMessageStream(userMessage, contextMessages)) {
        setState(() {
          _streamingText += word;
        });
        _scrollToBottom();
      }
      
      // Save complete AI message
      final aiMsg = Message(text: _streamingText, isUser: false);
      await dbService.saveMessage(aiMsg, _currentSessionId!);
      
      setState(() {
        _messages.add(aiMsg);
        _isLoading = false;
        _streamingText = '';
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _streamingText = '';
      });
    }
    
    _scrollToBottom();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme; // << use themed colors
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return Scaffold(
          key: _scaffoldKey,
          appBar: AppBar(
            elevation: 2,
            backgroundColor: cs.primary,
            leading: IconButton(
              icon: Icon(Icons.menu, color: cs.onPrimary),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            title: Row(
              children: [
                Icon(Icons.smart_toy, color: cs.onPrimary),
                const SizedBox(width: 10),
                Text('AI Assistant', style: TextStyle(color: cs.onPrimary)),
              ],
            ),
          ),
          drawer: _buildDrawer(themeProvider),
          body: Column(
            children: [
              Expanded(
                child: _messages.isEmpty && !_isLoading
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 80,
                              color: cs.surfaceVariant,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Start a conversation',
                              style: TextStyle(
                                fontSize: 18,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length + (_isLoading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index < _messages.length) {
                            final msg = _messages[index];

                            // Slide-in for messages on session switch (UI intact)
                            return SlideInMessage(
                              isUser: msg.isUser,
                              index: index,
                              run: _animRun,
                              child: MessageBubble(message: msg),
                            );
                          } else {
                            // Streaming message (keep as-is)
                            return MessageBubble(
                              message: Message(
                                text: _streamingText,
                                isUser: false,
                              ),
                              isStreaming: true,
                            );
                          }
                        },
                      ),
              ),
              
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: SafeArea(
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(25),
                          ),
                          child: TextField(
                            controller: _controller,
                            style: TextStyle(color: cs.onSurface),
                            decoration: InputDecoration(
                              hintText: 'Type a message...',
                              hintStyle: TextStyle(color: cs.onSurfaceVariant),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                            ),
                            maxLines: null,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: cs.primary,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: Icon(Icons.send, color: cs.onPrimary),
                          onPressed: _isLoading ? null : _sendMessage,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDrawer(ThemeProvider themeProvider) {
    final cs = Theme.of(context).colorScheme;
    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
            ),
            child: const SizedBox.expand(),
          ),

          ListTile(
            leading: Icon(
              Icons.add_circle_outline,
              color: cs.onSurface,
            ),
            title: Text(
              'New Chat',
              style: TextStyle(color: cs.onSurface),
            ),
            onTap: () async {
              await _createNewChat();
              // keep drawer open; now rows will animate left->right
            },
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.history,
                  color: cs.onSurfaceVariant,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text(
                  'Chat History',
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _chatSessions.length,
              itemBuilder: (context, index) {
                final session = _chatSessions[index];
                final isSelected = session.id == _currentSessionId;

                // Wrap the row container with left->right slide (staggered)
                return _SlideInLeft(
                  index: index,
                  run: _historyAnimRun,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected ? cs.primaryContainer : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.chat_bubble_outline,
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                      title: Text(
                        session.title,
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Colors.red,
                        ),
                        onPressed: () => _deleteSession(session.id!),
                      ),
                      onTap: () => _switchToSession(session.id!),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(),
          ListTile(
            leading: Icon(
              themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode,
              color: cs.onSurface,
            ),
            title: Text(
              themeProvider.isDarkMode ? 'Light Mode' : 'Dark Mode',
              style: TextStyle(color: cs.onSurface),
            ),
            trailing: Switch(
              value: themeProvider.isDarkMode,
              onChanged: (value) {
                themeProvider.toggleTheme();
              },
              activeColor: cs.primary,
            ),
            onTap: () {
              themeProvider.toggleTheme();
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// =================== Chat message slide-in (kept from earlier) ===================
class SlideInMessage extends StatefulWidget {
  final Widget child;
  final bool isUser;   // true => right->center, false => left->center
  final int index;     // stagger
  final int run;       // bump to replay

  final Duration base;
  final Duration step;

  const SlideInMessage({
    super.key,
    required this.child,
    required this.isUser,
    required this.index,
    required this.run,
    this.base = const Duration(milliseconds: 280),
    this.step = const Duration(milliseconds: 70),
  });

  @override
  State<SlideInMessage> createState() => _SlideInMessageState();
}

class _SlideInMessageState extends State<SlideInMessage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: _duration);
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  Duration get _duration =>
      widget.base + widget.step * widget.index.clamp(0, 60);

  @override
  void initState() {
    super.initState();
    _configure();
    _c.forward();
  }

  @override
  void didUpdateWidget(covariant SlideInMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.run != widget.run) {
      _c.duration = _duration;
      _c
        ..reset()
        ..forward();
    }
  }

  void _configure() {
    final beginDx = widget.isUser ? 0.22 : -0.22;
    _slide = Tween<Offset>(begin: Offset(beginDx, 0), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_c);
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: FadeTransition(opacity: _fade, child: widget.child),
    );
  }
}

/// =================== Chat history slide-in (NEW) ===================
class _SlideInLeft extends StatefulWidget {
  final Widget child;
  final int index;   // stagger
  final int run;     // bump to replay

  final Duration base;
  final Duration step;

  const _SlideInLeft({
    required this.child,
    required this.index,
    required this.run,
    this.base = const Duration(milliseconds: 220),
    this.step = const Duration(milliseconds: 55),
  });

  @override
  State<_SlideInLeft> createState() => _SlideInLeftState();
}

class _SlideInLeftState extends State<_SlideInLeft>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: _duration);
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  Duration get _duration =>
      widget.base + widget.step * widget.index.clamp(0, 60);

  @override
  void initState() {
    super.initState();
    _configure();
    _c.forward();
  }

  @override
  void didUpdateWidget(covariant _SlideInLeft oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.run != widget.run) {
      _c.duration = _duration;
      _c
        ..reset()
        ..forward();
    }
  }

  void _configure() {
    _slide = Tween<Offset>(begin: const Offset(-0.24, 0), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_c);
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: FadeTransition(opacity: _fade, child: widget.child),
    );
  }
}
