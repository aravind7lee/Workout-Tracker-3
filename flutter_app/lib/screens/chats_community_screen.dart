import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class ChatsCommunityScreen extends StatefulWidget {
  const ChatsCommunityScreen({super.key});

  @override
  State<ChatsCommunityScreen> createState() => _ChatsCommunityScreenState();
}

class _ChatsCommunityScreenState extends State<ChatsCommunityScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _chatRooms = ['general', 'prs', 'nutrition', 'form-check'];
  static const Map<String, String> _roomLabels = {
    'general': '# General',
    'prs': '# PRs',
    'nutrition': '# Nutrition',
    'form-check': '# Form Check',
  };

  static const List<String> _feedCategories = [
    'All',
    'General',
    'PRs',
    'Tips',
    'Nutrition',
    'Progress',
  ];

  late final TabController _tabController;
  final TextEditingController _chatCtrl = TextEditingController();
  final TextEditingController _postCtrl = TextEditingController();
  final ScrollController _chatScrollCtrl = ScrollController();

  AppState? _appState;
  bool _initialLoaded = false;
  Timer? _typingTimer;
  bool _isCurrentlyTyping = false;
  int _lastRenderedMsgCount = 0;
  String _selectedFeedCategory = 'All';
  String _postCategory = 'General';
  bool _sendingPost = false;
  final Set<String> _likingPostIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1 && !_tabController.indexIsChanging) {
        final s = _appState;
        if (s != null) unawaited(s.loadCommunityPosts());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _appState = context.read<AppState>();
    if (!_initialLoaded) {
      _initialLoaded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final s = _appState;
        if (s != null) {
          unawaited(s.switchChatRoom(s.activeChatRoom));
          unawaited(s.loadCommunityPosts());
        }
      });
    }
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    if (_isCurrentlyTyping && _appState != null) {
      _appState!.emitTyping(_appState!.activeChatRoom, false);
    }
    _tabController.dispose();
    _chatCtrl.dispose();
    _postCtrl.dispose();
    _chatScrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_chatScrollCtrl.hasClients) return;
      final target = _chatScrollCtrl.position.maxScrollExtent;
      if (animate) {
        _chatScrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _chatScrollCtrl.jumpTo(target);
      }
    });
  }

  void _onChatTextChanged(AppState state, String value, String room) {
    final hasText = value.trim().isNotEmpty;
    if (hasText && !_isCurrentlyTyping) {
      _isCurrentlyTyping = true;
      state.emitTyping(room, true);
    }
    _typingTimer?.cancel();
    if (hasText) {
      _typingTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        _isCurrentlyTyping = false;
        state.emitTyping(room, false);
      });
    } else if (_isCurrentlyTyping) {
      _isCurrentlyTyping = false;
      state.emitTyping(room, false);
    }
  }

  Future<void> _sendMessage(
    AppState state,
    String room, {
    String? overrideText,
    String type = 'text',
  }) async {
    final text = (overrideText ?? _chatCtrl.text).trim();
    if (text.isEmpty) return;

    _typingTimer?.cancel();
    if (_isCurrentlyTyping) {
      _isCurrentlyTyping = false;
      state.emitTyping(room, false);
    }
    if (overrideText == null) {
      _chatCtrl.clear();
    }

    await state.sendChatMessage(room, text, type: type);
    _scrollToBottom();
  }

  Future<void> _shareLatestPr(AppState state, String room) async {
    final prs = state.personalRecords.values.toList();
    if (prs.isEmpty) {
      _showSnack('Log a weighted workout set first to record a PR.');
      return;
    }
    prs.sort((a, b) {
      final dateCmp = b.achievedAt.compareTo(a.achievedAt);
      if (dateCmp != 0) return dateCmp;
      return b.maxWeight.compareTo(a.maxWeight);
    });
    final latest = prs.first;
    final wText = _formatNumber(latest.maxWeight);
    final msg = 'New PR on ${latest.exerciseName}: $wText kg x ${latest.maxReps} reps!';
    await _sendMessage(state, room, overrideText: msg, type: 'pr');
  }

  Future<void> _shareLastWorkout(AppState state, String room) async {
    if (state.workouts.isEmpty) {
      _showSnack('Log a workout first to share your session.');
      return;
    }
    final latest = state.workouts.first;
    final summary = _formatWorkoutSummary(latest);
    await _sendMessage(state, room, overrideText: summary, type: 'workout');
  }

  String _formatWorkoutSummary(WorkoutSessionRecord w) {
    final volStr = _formatNumber(w.totalVolume);
    final exList = w.exercises.isEmpty
        ? 'General session'
        : w.exercises
                .take(4)
                .map((e) => '${e.exerciseName} (${e.sets.length} sets)')
                .join(', ') +
            (w.exercises.length > 4 ? ' +${w.exercises.length - 4} more' : '');
    return '${w.title} • ${w.durationMinutes} min • $volStr kg volume\nExercises: $exList';
  }

  String _buildWorkoutPostRecap(WorkoutSessionRecord w) {
    final volStr = _formatNumber(w.totalVolume);
    final lines = <String>[
      'Workout Recap: ${w.title}',
      '${w.durationMinutes} min • $volStr kg volume • ${w.calories} kcal',
    ];
    if (w.exercises.isNotEmpty) {
      final preview = w.exercises.take(5).map((e) {
        if (e.sets.isEmpty) return '• ${e.exerciseName}';
        final best = e.sets.reduce(
          (a, b) => (a.weight * a.reps) >= (b.weight * b.reps) ? a : b,
        );
        final bestStr = best.weight > 0
            ? ' (top ${_formatNumber(best.weight)}kg x ${best.reps})'
            : '';
        return '• ${e.exerciseName}: ${e.sets.length} sets$bestStr';
      }).join('\n');
      lines.add(preview);
      if (w.exercises.length > 5) {
        lines.add('+${w.exercises.length - 5} more exercises');
      }
    }
    return lines.join('\n');
  }

  void _attachLastWorkoutToPost(AppState state) {
    if (state.workouts.isEmpty) {
      _showSnack('Log a workout first to attach a recap.');
      return;
    }
    final latest = state.workouts.first;
    final recap = _buildWorkoutPostRecap(latest);
    final existing = _postCtrl.text.trim();
    var combined = existing.isEmpty ? recap : '$existing\n\n$recap';
    if (combined.length > 500) {
      combined = '${combined.substring(0, 497)}...';
    }
    setState(() {
      _postCtrl.text = combined;
      _postCtrl.selection = TextSelection.collapsed(offset: combined.length);
    });
    _showSnack('Attached "${latest.title}" recap to post.');
  }

  Future<void> _confirmDeleteChatMessage(
    AppState state,
    ChatMessageRecord msg,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Message?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          'Remove this message from ${_roomLabels[msg.room] ?? '#${msg.room}'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.deleteOwnChatMessage(msg);
    _showSnack('Message deleted.');
  }

  Future<void> _confirmDeletePost(
    AppState state,
    CommunityPostRecord post,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Post?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'Are you sure you want to remove this community post?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.deleteCommunityPost(post);
    _showSnack('Post deleted.');
  }

  Future<void> _switchRoom(AppState state, String room) async {
    final previous = state.activeChatRoom;
    if (previous != room && _isCurrentlyTyping) {
      _typingTimer?.cancel();
      _isCurrentlyTyping = false;
      state.emitTyping(previous, false);
    }
    _lastRenderedMsgCount = 0;
    await state.switchChatRoom(room);
    _scrollToBottom(animate: false);
  }

  Future<void> _createPost(AppState state) async {
    final content = _postCtrl.text.trim();
    if (content.isEmpty) {
      _showSnack('Write something to share with the community.');
      return;
    }
    setState(() => _sendingPost = true);
    try {
      await state.createCommunityPost(content, _postCategory);
      if (!mounted) return;
      _postCtrl.clear();
      FocusScope.of(context).unfocus();
      _showSnack(
        state.isCloudUser && state.isOnline
            ? 'Post shared with community.'
            : 'Post cached offline & queued for sync.',
      );
    } finally {
      if (mounted) setState(() => _sendingPost = false);
    }
  }

  Future<void> _handleToggleLike(AppState state, CommunityPostRecord post) async {
    if (!state.isCloudUser) {
      _showSnack('Sign in with a cloud account to like posts.');
      return;
    }
    if (!state.isOnline) {
      _showSnack('You are offline. Connect to the internet to like posts.');
      return;
    }
    final remoteId = post.remoteId;
    if (remoteId == null || remoteId.isEmpty) {
      _showSnack('This post is still pending sync.');
      return;
    }
    if (_likingPostIds.contains(remoteId)) return;

    setState(() => _likingPostIds.add(remoteId));
    try {
      await ApiService.instance.togglePostLike(remoteId);
      await state.loadCommunityPosts();
    } catch (e) {
      _showSnack('Could not update like: ${_cleanError(e)}');
    } finally {
      if (mounted) setState(() => _likingPostIds.remove(remoteId));
    }
  }

  void _openCommentsSheet(CommunityPostRecord post) {
    final commentCtrl = TextEditingController();
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Consumer<AppState>(
              builder: (ctx, state, _) {
                final latestPost = state.communityPosts.firstWhere(
                  (p) => p.localId == post.localId,
                  orElse: () => post,
                );
                final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
                final canComment = state.isCloudUser &&
                    state.isOnline &&
                    (latestPost.remoteId?.isNotEmpty ?? false);

                Future<void> submitComment() async {
                  final text = commentCtrl.text.trim();
                  if (text.isEmpty || submitting) return;
                  setSheetState(() => submitting = true);
                  try {
                    await ApiService.instance.commentOnPost(
                      latestPost.remoteId!,
                      text,
                    );
                    commentCtrl.clear();
                    await state.loadCommunityPosts();
                  } catch (e) {
                    if (mounted) _showSnack('Comment failed: ${_cleanError(e)}');
                  } finally {
                    if (ctx.mounted) setSheetState(() => submitting = false);
                  }
                }

                return Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + bottomInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.72,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Comments (${latestPost.comments.length})',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${latestPost.authorName} • ${latestPost.category}',
                          style: TextStyle(
                            fontSize: 12,
                            color: _mutedColor(ctx),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          child: latestPost.comments.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 28),
                                  child: Center(
                                    child: Text(
                                      'No comments yet. Start the discussion!',
                                      style: TextStyle(color: _mutedColor(ctx)),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: latestPost.comments.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                                  itemBuilder: (_, idx) {
                                    final c = latestPost.comments[idx];
                                    return Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: _cardColor(ctx),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: _borderColor(ctx)),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                c.authorName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              Text(
                                                _formatRelativeTime(c.createdAt),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: _mutedColor(ctx),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(c.content, style: const TextStyle(fontSize: 14)),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                        const SizedBox(height: 12),
                        if (canComment)
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: commentCtrl,
                                  decoration: const InputDecoration(
                                    hintText: 'Write a comment...',
                                  ),
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => submitComment(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: GrindColors.red,
                                  minimumSize: const Size(52, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: submitting ? null : submitComment,
                                child: submitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded, size: 18),
                              ),
                            ],
                          )
                        else
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: GrindColors.amber.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: GrindColors.amber.withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Text(
                              'Cloud sign-in & internet connection required to post comments.',
                              style: TextStyle(fontSize: 12, color: GrindColors.amber),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    ).whenComplete(commentCtrl.dispose);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Color _cardColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkCard
          : GrindColors.lightCard;

  Color _borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkBorder
          : GrindColors.lightBorder;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkMuted
          : GrindColors.lightMuted;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;

    final tabBar = TabBar(
      controller: _tabController,
      indicatorColor: GrindColors.red,
      indicatorWeight: 3,
      labelColor: Theme.of(context).colorScheme.onSurface,
      unselectedLabelColor: _mutedColor(context),
      labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      tabs: const [
        Tab(icon: Icon(Icons.forum_rounded, size: 18), text: 'Live Gym Chat'),
        Tab(icon: Icon(Icons.dynamic_feed_rounded, size: 18), text: 'Community Feed'),
      ],
    );

    final tabViews = TabBarView(
      controller: _tabController,
      children: [
        _buildLiveChatTab(context, state),
        _buildCommunityFeedTab(context, state),
      ],
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 14, 0),
            color: Theme.of(context).colorScheme.surface,
            child: Row(
              children: [
                const Text(
                  'CHATS & COMMUNITY',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                _buildConnectionPill(state),
              ],
            ),
          ),
          Container(
            color: Theme.of(context).colorScheme.surface,
            child: tabBar,
          ),
          Expanded(child: tabViews),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('CHATS & COMMUNITY'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: _buildConnectionPill(state)),
          ),
        ],
        bottom: tabBar,
      ),
      body: tabViews,
    );
  }

  Widget _buildConnectionPill(AppState state) {
    if (state.socketConnected) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: GrindColors.emerald.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: GrindColors.emerald.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: GrindColors.emerald,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Live • ${state.onlineAthletes} Online',
              style: const TextStyle(
                color: GrindColors.emerald,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: GrindColors.amber.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: GrindColors.amber.withValues(alpha: 0.5)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 13, color: GrindColors.amber),
          SizedBox(width: 5),
          Text(
            'Offline Cached',
            style: TextStyle(
              color: GrindColors.amber,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveChatTab(BuildContext context, AppState state) {
    final room = state.activeChatRoom;
    final messages = state.messagesForRoom(room);
    final typingUsers = state
        .typingForRoom(room)
        .where((name) => name != state.currentUser?.name)
        .toList();

    if (messages.length != _lastRenderedMsgCount) {
      _lastRenderedMsgCount = messages.length;
      _scrollToBottom(animate: messages.isNotEmpty);
    }

    final currentUid = state.currentUser?.id ?? 'offline-guest';

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(bottom: BorderSide(color: _borderColor(context))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _chatRooms.map((r) {
                    final selected = r == room;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_roomLabels[r] ?? '#$r'),
                        selected: selected,
                        onSelected: (_) => _switchRoom(state, r),
                        selectedColor: GrindColors.red,
                        backgroundColor: _cardColor(context),
                        side: BorderSide(
                          color: selected ? GrindColors.red : _borderColor(context),
                        ),
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Room: ${_roomLabels[room] ?? room} • ${messages.length} messages',
                    style: TextStyle(fontSize: 11, color: _mutedColor(context)),
                  ),
                  if (!state.socketConnected)
                    const Text(
                      'Cached in SQLite • Auto-syncs online',
                      style: TextStyle(
                        fontSize: 11,
                        color: GrindColors.amber,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 44,
                          color: _mutedColor(context),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No messages in ${_roomLabels[room] ?? room} yet',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Drop a message or share your latest PR below.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _chatScrollCtrl,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == currentUid;
                    return _buildChatBubble(context, state, msg, isMe);
                  },
                ),
        ),
        if (typingUsers.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            color: Theme.of(context).colorScheme.surface,
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: GrindColors.red,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    typingUsers.length == 1
                        ? '${typingUsers.first} is typing...'
                        : '${typingUsers.join(', ')} are typing...',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: _mutedColor(context),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: _borderColor(context))),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(
                          Icons.emoji_events_rounded,
                          size: 16,
                          color: GrindColors.amber,
                        ),
                        label: const Text('Share My Latest PR'),
                        backgroundColor: GrindColors.amber.withValues(alpha: 0.12),
                        side: BorderSide(
                          color: GrindColors.amber.withValues(alpha: 0.45),
                        ),
                        labelStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: GrindColors.amber,
                        ),
                        onPressed: () => _shareLatestPr(state, room),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(
                          Icons.fitness_center_rounded,
                          size: 16,
                          color: GrindColors.emerald,
                        ),
                        label: const Text('Share Last Workout'),
                        backgroundColor: GrindColors.emerald.withValues(alpha: 0.12),
                        side: BorderSide(
                          color: GrindColors.emerald.withValues(alpha: 0.45),
                        ),
                        labelStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: GrindColors.emerald,
                        ),
                        onPressed: () => _shareLastWorkout(state, room),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatCtrl,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onChanged: (val) => _onChatTextChanged(state, val, room),
                        onSubmitted: (_) => _sendMessage(state, room),
                        decoration: InputDecoration(
                          hintText: 'Message ${_roomLabels[room] ?? room}...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: GrindColors.red,
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _sendMessage(state, room),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatBubble(
    BuildContext context,
    AppState state,
    ChatMessageRecord msg,
    bool isMe,
  ) {
    final isPr = msg.messageType == 'pr';
    final isWorkout = msg.messageType == 'workout';

    final Color bubbleBg;
    final Color? borderColor;
    if (isMe) {
      bubbleBg = isWorkout ? const Color(0xFF14532D) : GrindColors.red;
      borderColor = isWorkout
          ? GrindColors.emerald.withValues(alpha: 0.55)
          : (isPr ? GrindColors.amber.withValues(alpha: 0.65) : null);
    } else if (isPr) {
      bubbleBg = GrindColors.amber.withValues(alpha: 0.14);
      borderColor = GrindColors.amber.withValues(alpha: 0.5);
    } else if (isWorkout) {
      bubbleBg = GrindColors.emerald.withValues(alpha: 0.12);
      borderColor = GrindColors.emerald.withValues(alpha: 0.5);
    } else {
      bubbleBg = _cardColor(context);
      borderColor = _borderColor(context);
    }

    final textColor = isMe ? Colors.white : Theme.of(context).colorScheme.onSurface;
    final subColor = isMe ? Colors.white.withValues(alpha: 0.8) : _mutedColor(context);

    final bubbleContent = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: bubbleBg,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isMe ? 16 : 4),
          bottomRight: Radius.circular(isMe ? 4 : 16),
        ),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  msg.senderName,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isMe ? Colors.white.withValues(alpha: 0.92) : GrindColors.red,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isPr) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: isMe
                        ? Colors.white.withValues(alpha: 0.2)
                        : GrindColors.amber.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.emoji_events_rounded,
                        size: 10,
                        color: isMe ? Colors.white : GrindColors.amber,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'PR',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: isMe ? Colors.white : GrindColors.amber,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (isWorkout) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: isMe
                        ? GrindColors.emerald.withValues(alpha: 0.28)
                        : GrindColors.emerald.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.fitness_center_rounded,
                        size: 10,
                        color: isMe ? Colors.white : GrindColors.emerald,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'WORKOUT',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: isMe ? Colors.white : GrindColors.emerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          if (isWorkout)
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: isMe
                    ? Colors.black.withValues(alpha: 0.18)
                    : GrindColors.emerald.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isMe
                      ? Colors.white.withValues(alpha: 0.16)
                      : GrindColors.emerald.withValues(alpha: 0.28),
                ),
              ),
              child: Text(
                msg.message,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                  height: 1.35,
                ),
              ),
            )
          else
            Text(
              msg.message,
              style: TextStyle(fontSize: 14, color: textColor, height: 1.32),
            ),
          const SizedBox(height: 5),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatClock(msg.createdAt),
                style: TextStyle(fontSize: 10, color: subColor),
              ),
              if (msg.pending) ...[
                const SizedBox(width: 5),
                Icon(
                  Icons.schedule_rounded,
                  size: 12,
                  color: isMe ? Colors.white.withValues(alpha: 0.85) : GrindColors.amber,
                ),
              ],
              if (isMe) ...[
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _confirmDeleteChatMessage(state, msg),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: isMe
            ? GestureDetector(
                onLongPress: () => _confirmDeleteChatMessage(state, msg),
                child: bubbleContent,
              )
            : bubbleContent,
      ),
    );
  }

  Widget _buildCommunityFeedTab(BuildContext context, AppState state) {
    final allPosts = state.communityPosts;
    final filtered = _selectedFeedCategory == 'All'
        ? allPosts
        : allPosts
            .where((p) => p.category.toLowerCase() == _selectedFeedCategory.toLowerCase())
            .toList();

    return RefreshIndicator(
      color: GrindColors.red,
      onRefresh: state.loadCommunityPosts,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'CREATE POST',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _attachLastWorkoutToPost(state),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: GrindColors.emerald.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: GrindColors.emerald.withValues(alpha: 0.5),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.fitness_center_rounded,
                                size: 13,
                                color: GrindColors.emerald,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Attach Last Workout',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: GrindColors.emerald,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _postCtrl,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      hintText: 'Share a PR, training tip, meal win, or progress update...',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _feedCategories.where((c) => c != 'All').map((cat) {
                        final selected = _postCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(cat),
                            selected: selected,
                            onSelected: (_) => setState(() => _postCategory = cat),
                            selectedColor: GrindColors.red,
                            backgroundColor: Theme.of(context).colorScheme.surface,
                            side: BorderSide(
                              color: selected ? GrindColors.red : _borderColor(context),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: GrindColors.red,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _sendingPost ? null : () => _createPost(state),
                      icon: _sendingPost
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.post_add_rounded, size: 18),
                      label: const Text(
                        'Publish Post',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _feedCategories.map((cat) {
                final selected = _selectedFeedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedFeedCategory = cat),
                    selectedColor: GrindColors.red,
                    checkmarkColor: Colors.white,
                    backgroundColor: _cardColor(context),
                    side: BorderSide(
                      color: selected ? GrindColors.red : _borderColor(context),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
                child: Column(
                  children: [
                    Icon(Icons.article_outlined, size: 40, color: _mutedColor(context)),
                    const SizedBox(height: 10),
                    Text(
                      _selectedFeedCategory == 'All'
                          ? 'No community posts yet'
                          : 'No posts in $_selectedFeedCategory',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Publish the first update above or pull down to refresh.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                    ),
                  ],
                ),
              ),
            )
          else
            ...filtered.map((post) => _buildPostCard(context, state, post)),
        ],
      ),
    );
  }

  Widget _buildPostCard(
    BuildContext context,
    AppState state,
    CommunityPostRecord post,
  ) {
    final isLiking = post.remoteId != null && _likingPostIds.contains(post.remoteId);
    final initial = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()[0].toUpperCase()
        : 'G';
    final currentUser = state.currentUser;
    final isOwnPost = currentUser != null &&
        ((post.authorId.isNotEmpty && post.authorId == currentUser.id) ||
            post.authorName == currentUser.name);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: GrindColors.red.withValues(alpha: 0.16),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: GrindColors.red,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.authorName,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _formatRelativeTime(post.createdAt),
                        style: TextStyle(fontSize: 11, color: _mutedColor(context)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: GrindColors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    post.category,
                    style: const TextStyle(
                      color: GrindColors.red,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (post.pending) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: GrindColors.amber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: GrindColors.amber.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 11, color: GrindColors.amber),
                        SizedBox(width: 3),
                        Text(
                          'Pending',
                          style: TextStyle(
                            color: GrindColors.amber,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 11),
            Text(
              post.content,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: _borderColor(context)),
            const SizedBox(height: 6),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: isLiking ? null : () => _handleToggleLike(state, post),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        if (isLiking)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          Icon(
                            post.likedByMe
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 19,
                            color: post.likedByMe ? GrindColors.red : _mutedColor(context),
                          ),
                        const SizedBox(width: 6),
                        Text(
                          '${post.likesCount}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: post.likedByMe ? GrindColors.red : _mutedColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _openCommentsSheet(post),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          Icons.mode_comment_outlined,
                          size: 18,
                          color: _mutedColor(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${post.comments.length} Comments',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _mutedColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isOwnPost) ...[
                  const Spacer(),
                  IconButton(
                    tooltip: 'Delete post',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _confirmDeletePost(state, post),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: _mutedColor(context),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatClock(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatRelativeTime(DateTime dt) {
    final local = dt.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${local.day}/${local.month}/${local.year}';
  }

  String _formatNumber(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  String _cleanError(Object e) => e.toString().replaceFirst('Exception: ', '');
}
