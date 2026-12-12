import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/moderation_filter.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'privacy_legal_screen.dart';
import 'activity_history_screen.dart';

class ChatsCommunityScreen extends StatefulWidget {
  const ChatsCommunityScreen({super.key});

  @override
  State<ChatsCommunityScreen> createState() => _ChatsCommunityScreenState();
}

class _ChatsCommunityScreenState extends State<ChatsCommunityScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _feedCategories = [
    'All',
    'General',
    'PRs',
    'Tips',
    'Nutrition',
    'Progress',
  ];

  late final TabController _tabController;
  final TextEditingController _channelSearchCtrl = TextEditingController();
  final TextEditingController _postCtrl = TextEditingController();

  AppState? _appState;
  bool _initialLoaded = false;
  String _selectedFeedCategory = 'All';
  String _postCategory = 'General';
  bool _sendingPost = false;
  final Set<String> _likingPostIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
          unawaited(s.loadChatRooms());
          unawaited(s.loadChatRoomMessages(s.activeChatRoom));
          unawaited(s.loadCommunityPosts());
        }
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _channelSearchCtrl.dispose();
    _postCtrl.dispose();
    super.dispose();
  }

  void _openRoom(AppState state, ChatRoomInfo room, {required bool isTablet}) {
    unawaited(state.switchChatRoom(room.id));
    if (isTablet) {
      unawaited(state.setConversationOpen(room.id));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ChatConversationScaffold(room: room),
      ),
    );
  }

  Future<void> _confirmDeletePost(
    AppState state,
    CommunityPostRecord post,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('Are you sure you want to remove this community post?'),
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

  Future<void> _createPost(AppState state) async {
    if (_sendingPost) return;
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
            : 'Post will publish when you reconnect.',
      );
    } catch (e) {
      _showSnack(_cleanError(e));
    } finally {
      if (mounted) setState(() => _sendingPost = false);
    }
  }

  Future<void> _handleToggleLike(AppState state, CommunityPostRecord post) async {
    if (!state.isCloudUser) {
      _showSnack('Sign in to like posts.');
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

  void _openCommentsSheet(CommunityPostRecord post) {
    final commentCtrl = TextEditingController();
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                  if (containsObjectionableUgc(text)) {
                    _showSnack(
                      'Comment violates GRIND-X Community Guidelines.',
                    );
                    return;
                  }
                  setSheetState(() => submitting = true);
                  try {
                    await ApiService.instance.commentOnPost(latestPost.remoteId!, text);
                    commentCtrl.clear();
                    await state.loadCommunityPosts();
                  } catch (e) {
                    if (mounted) _showSnack('Comment failed: ${_cleanError(e)}');
                  } finally {
                    if (ctx.mounted) setSheetState(() => submitting = false);
                  }
                }

                final visibleComments = latestPost.comments
                    .where((c) =>
                        c.authorId.isEmpty ||
                        !state.blockedUserIds.contains(c.authorId))
                    .toList(growable: false);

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
                              color: GrindColors.mutedOf(ctx).withValues(alpha: 0.4),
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
                          style: GrindText.caption(ctx),
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          child: visibleComments.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 28),
                                  child: GrindEmptyState(
                                    icon: Icons.mode_comment_outlined,
                                    title: 'No comments yet',
                                    subtitle: 'Start the discussion below.',
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: visibleComments.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                                  itemBuilder: (_, idx) {
                                    final c = visibleComments[idx];
                                    final currentUser = state.currentUser;
                                    final isOwnComment = currentUser != null &&
                                        ((c.authorId.isNotEmpty &&
                                                c.authorId == currentUser.id) ||
                                            c.authorName == currentUser.name);
                                    return GrindSurfaceCard(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  c.authorName,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Text(
                                                _formatRelativeTime(c.createdAt),
                                                style: GrindText.caption(ctx),
                                              ),
                                              if (!isOwnComment)
                                                PopupMenuButton<String>(
                                                  tooltip: 'Comment moderation',
                                                  padding: EdgeInsets.zero,
                                                  iconSize: 18,
                                                  onSelected: (action) {
                                                    if (action == 'report') {
                                                      unawaited(
                                                        showReportContentDialog(
                                                          ctx,
                                                          state: state,
                                                          targetType: 'comment',
                                                          targetId:
                                                              '${latestPost.remoteId ?? latestPost.localId}:$idx',
                                                          targetAuthorId: c.authorId,
                                                          targetAuthorName:
                                                              c.authorName,
                                                          contentPreview: c.content,
                                                        ),
                                                      );
                                                    } else if (action == 'block' &&
                                                        c.authorId.isNotEmpty) {
                                                      unawaited(
                                                        confirmBlockUserDialog(
                                                          ctx,
                                                          state: state,
                                                          userId: c.authorId,
                                                          userName: c.authorName,
                                                        ),
                                                      );
                                                    }
                                                  },
                                                  itemBuilder: (_) => [
                                                    const PopupMenuItem<String>(
                                                      value: 'report',
                                                      child: Text('Report Comment'),
                                                    ),
                                                    if (c.authorId.isNotEmpty)
                                                      const PopupMenuItem<String>(
                                                        value: 'block',
                                                        child: Text('Block Athlete'),
                                                      ),
                                                  ],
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
                                  decoration: const InputDecoration(hintText: 'Write a comment...'),
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => submitComment(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(52, 48),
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
                          const GrindErrorState(
                            message: 'Sign in and connect to post comments.',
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
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final unreadTotal = state.totalUnreadChatCount;

    final tabBar = TabBar(
      controller: _tabController,
      indicatorColor: GrindColors.red,
      indicatorWeight: 3,
      labelColor: Theme.of(context).colorScheme.onSurface,
      unselectedLabelColor: GrindColors.mutedOf(context),
      labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      tabs: [
        Tab(
          icon: const Icon(Icons.forum_rounded, size: 18),
          text: unreadTotal > 0 ? 'Channels ($unreadTotal)' : 'Channels',
        ),
        const Tab(icon: Icon(Icons.dynamic_feed_rounded, size: 18), text: 'Feed'),
        const Tab(icon: Icon(Icons.people_outline_rounded, size: 18), text: 'Users'),
      ],
    );

    final tabViews = TabBarView(
      controller: _tabController,
      children: [
        _buildChannelsTab(context, state),
        _buildCommunityFeedTab(context, state),
        const ChatUsersList(),
      ],
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(GrindLayout.gutter(context), 10, GrindLayout.gutter(context), 0),
            color: GrindColors.surfaceOf(context),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Community',
                    style: GrindText.sectionTitle(context),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: _buildConnectionPill(state)),
              ],
            ),
          ),
          Container(
            color: GrindColors.surfaceOf(context),
            child: tabBar,
          ),
          Expanded(child: tabViews),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Community'),
        actions: [
          const HistoryCalendarButton(),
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
    if (!state.isCloudUser) {
      return const GrindStatusBadge(
        label: 'Guest · Read only',
        icon: Icons.person_off_rounded,
        color: GrindColors.amber,
        compact: true,
      );
    }
    if (state.socketConnected) {
      return GrindStatusBadge(
        label: 'Live • ${state.onlineAthletes} Online',
        icon: Icons.circle,
        color: GrindColors.emerald,
        compact: true,
      );
    }
    return const GrindStatusBadge(
      label: 'Offline Cached',
      icon: Icons.cloud_off_rounded,
      color: GrindColors.amber,
      compact: true,
    );
  }

  Widget _buildChannelsTab(BuildContext context, AppState state) {
    final isWide = GrindLayout.isWideTablet(context);
    final listView = _buildConversationListPane(context, state, isTabletSplit: isWide);

    if (!isWide) {
      return GrindPageContainer(child: listView);
    }

    final activeRoom = state.chatRooms.firstWhere(
      (r) => r.id == state.activeChatRoom,
      orElse: () => state.chatRooms.first,
    );

    return Row(
      children: [
        SizedBox(
          width: 340,
          child: Container(
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: GrindColors.borderOf(context))),
            ),
            child: listView,
          ),
        ),
        Expanded(
          child: _ChatConversationBody(
            key: ValueKey('split_${activeRoom.id}'),
            room: activeRoom,
          ),
        ),
      ],
    );
  }

  Widget _buildConversationListPane(
    BuildContext context,
    AppState state, {
    required bool isTabletSplit,
  }) {
    final query = _channelSearchCtrl.text.trim().toLowerCase();
    final rooms = state.chatRooms.where((r) {
      if (query.isEmpty) return true;
      return r.name.toLowerCase().contains(query) ||
          r.description.toLowerCase().contains(query) ||
          r.id.toLowerCase().contains(query);
    }).toList();

    final gutter = GrindLayout.gutter(context);

    return RefreshIndicator(
      color: GrindColors.red,
      onRefresh: () async {
        await state.loadChatRooms();
        await state.loadChatRoomMessages(state.activeChatRoom);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (!state.isCloudUser) ...[
            const GrindErrorState(
              message:
                  'Sign in to message users and join channels.',
            ),
            const SizedBox(height: 12),
          ] else if (!state.isOnline) ...[
            const GrindErrorState(
              message:
                  'You are offline. Cached conversations stay readable and messages queued offline can be retried once reconnected.',
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _channelSearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Filter channels by topic...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 14),
          GrindSectionHeader(
            title: 'Gym Channels',
            subtitle: state.socketConnected
                ? '${state.onlineAthletes} athletes online right now'
                : 'Your gym channels',
          ),
          const SizedBox(height: 10),
          if (rooms.isEmpty)
            const GrindEmptyState(
              icon: Icons.search_off_rounded,
              title: 'No matching channel',
              subtitle: 'Try clearing the search query to see all gym channels.',
            )
          else
            ...rooms.map((room) {
              final msgs = state.messagesForRoom(room.id);
              final latest = msgs.isNotEmpty ? msgs.last : null;
              final unread = state.unreadCountForRoom(room.id);
              final selected = isTabletSplit && state.activeChatRoom == room.id;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GrindSurfaceCard(
                  onTap: () => _openRoom(state, room, isTablet: isTabletSplit),
                  elevated: true,
                  glowColor: selected ? GrindColors.red : null,
                  accentBorderColor:
                      selected ? GrindColors.red.withValues(alpha: 0.65) : null,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: (selected ? GrindColors.red : GrindColors.cyan)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _iconForRoom(room.id),
                          color: selected ? GrindColors.red : GrindColors.cyan,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    room.id.startsWith('dm:') ? room.name : '# ${room.name}',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (latest != null)
                                  Text(
                                    _formatClockOrDay(latest.createdAt),
                                    style: GrindText.caption(context),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              latest != null
                                  ? '${latest.senderName}: ${latest.message}'
                                  : room.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: GrindColors.mutedOf(context),
                                fontWeight: latest != null ? FontWeight.w600 : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (unread > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: GrindColors.red,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      else
                        Icon(
                          Icons.chevron_right_rounded,
                          color: GrindColors.mutedOf(context),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  IconData _iconForRoom(String roomId) {
    return switch (roomId) {
      'prs' => Icons.emoji_events_rounded,
      'nutrition' => Icons.restaurant_rounded,
      'form-check' => Icons.videocam_outlined,
      _ => Icons.forum_rounded,
    };
  }

  Widget _buildCommunityFeedTab(BuildContext context, AppState state) {
    final allPosts = state.communityPosts;
    final filtered = _selectedFeedCategory == 'All'
        ? allPosts
        : allPosts
            .where((p) => p.category.toLowerCase() == _selectedFeedCategory.toLowerCase())
            .toList();
    final gutter = GrindLayout.gutter(context);

    return RefreshIndicator(
      color: GrindColors.red,
      onRefresh: state.loadCommunityPosts,
      child: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrivacyLegalScreen(),
                ),
              ),
              child: GrindSurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                accentBorderColor: GrindColors.emerald.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: GrindColors.emerald,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Respect athletes • Tap any post menu to report or block (${state.blockedUserIds.length} blocked)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: GrindColors.mutedOf(context),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: GrindColors.mutedOf(context),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            GrindSurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'CREATE POST',
                          style: GrindText.eyebrow(GrindColors.red),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ActionChip(
                          avatar: const Icon(
                            Icons.fitness_center_rounded,
                            size: 14,
                            color: GrindColors.emerald,
                          ),
                          label: const Text(
                            'Attach Last Workout',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: () => _attachLastWorkoutToPost(state),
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
                            labelStyle: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(),
                      onPressed: _sendingPost ? null : () => _createPost(state),
                      icon: _sendingPost
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.post_add_rounded, size: 18),
                      label: const Text('Publish Post'),
                    ),
                  ),
                ],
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
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (state.communityError != null) ...[
              GrindErrorState(
                message: state.communityError!,
                onRetry: state.isCloudUser && state.isOnline ? state.loadCommunityPosts : null,
              ),
              const SizedBox(height: 12),
            ],
            if (state.communityLoading && filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: GrindLoadingState(message: 'Loading community feed...'),
              )
            else if (filtered.isEmpty)
              GrindEmptyState(
                icon: Icons.article_outlined,
                title: _selectedFeedCategory == 'All'
                    ? 'No community posts yet'
                    : 'No posts in $_selectedFeedCategory',
                subtitle: 'Publish the first update above or pull down to refresh.',
              )
            else
              ...filtered.map((post) => _buildPostCard(context, state, post)),
          ],
        ),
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

    return GrindSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      elevated: true,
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
                  style: const TextStyle(color: GrindColors.red, fontWeight: FontWeight.w900),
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
                    Text(_formatRelativeTime(post.createdAt), style: GrindText.caption(context)),
                  ],
                ),
              ),
              GrindStatusBadge(
                label: post.category,
                icon: Icons.tag_rounded,
                color: GrindColors.red,
                compact: true,
              ),
              if (post.pending) ...[
                const SizedBox(width: 6),
                const GrindStatusBadge(
                  label: 'Pending',
                  icon: Icons.schedule_rounded,
                  color: GrindColors.amber,
                  compact: true,
                ),
              ],
              if (!isOwnPost) ...[
                const SizedBox(width: 2),
                PopupMenuButton<String>(
                  tooltip: 'Post safety options',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 19,
                    color: GrindColors.mutedOf(context),
                  ),
                  onSelected: (action) {
                    if (action == 'report') {
                      unawaited(
                        showReportContentDialog(
                          context,
                          state: state,
                          targetType: 'post',
                          targetId: post.remoteId ?? post.localId,
                          targetAuthorId: post.authorId,
                          targetAuthorName: post.authorName,
                          contentPreview: post.content,
                        ),
                      );
                    } else if (action == 'block' && post.authorId.isNotEmpty) {
                      unawaited(
                        confirmBlockUserDialog(
                          context,
                          state: state,
                          userId: post.authorId,
                          userName: post.authorName,
                        ),
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<String>(
                      value: 'report',
                      child: Row(
                        children: [
                          Icon(Icons.flag_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Report Post'),
                        ],
                      ),
                    ),
                    if (post.authorId.isNotEmpty)
                      const PopupMenuItem<String>(
                        value: 'block',
                        child: Row(
                          children: [
                            Icon(Icons.block_rounded,
                                size: 18, color: GrindColors.red),
                            SizedBox(width: 8),
                            Text('Block Athlete'),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 11),
          Text(post.content, style: const TextStyle(fontSize: 14, height: 1.4)),
          const SizedBox(height: 12),
          Divider(height: 1, color: GrindColors.borderOf(context)),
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
                          post.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 19,
                          color: post.likedByMe ? GrindColors.red : GrindColors.mutedOf(context),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.likesCount}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: post.likedByMe ? GrindColors.red : GrindColors.mutedOf(context),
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
                        color: GrindColors.mutedOf(context),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.comments.length} Comments',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: GrindColors.mutedOf(context),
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
                  onPressed: () => _confirmDeletePost(state, post),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: GrindColors.mutedOf(context),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatClockOrDay(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    return '${local.day}/${local.month}';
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

class _ChatConversationScaffold extends StatelessWidget {
  final ChatRoomInfo room;

  const _ChatConversationScaffold({required this.room, this.draft});

  final String? draft;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '# ${room.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            Text(
              state.socketConnected
                  ? (room.id.startsWith('dm:') ? 'Private chat · Messages expire after 14 days' : 'Real-time • ${state.onlineAthletes} online')
                  : 'Offline',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: state.socketConnected ? GrindColors.emerald : GrindColors.amber,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Messages',
            onPressed: state.isCloudUser && state.isOnline
                ? () => state.loadChatRoomMessages(room.id)
                : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _ChatConversationBody(room: room, draft: draft),
    );
  }
}

class _ChatConversationBody extends StatefulWidget {
  final ChatRoomInfo room;

  const _ChatConversationBody({super.key, required this.room, this.draft});

  final String? draft;

  @override
  State<_ChatConversationBody> createState() => _ChatConversationBodyState();
}

class _ChatConversationBodyState extends State<_ChatConversationBody> {
  final TextEditingController _chatCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  AppState? _appState;
  Timer? _typingTimer;
  bool _isCurrentlyTyping = false;
  bool _isSending = false;
  String? _lastNewestMsgKey;

  @override
  void initState() {
    super.initState();
    _chatCtrl.text = widget.draft ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = context.read<AppState>();
      _appState = s;
      unawaited(s.setConversationOpen(widget.room.id));
      unawaited(s.loadChatRoomMessages(widget.room.id));
      _scrollToBottom(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _ChatConversationBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.room.id != widget.room.id) {
      _typingTimer?.cancel();
      if (_isCurrentlyTyping) {
        _isCurrentlyTyping = false;
        _appState?.emitTyping(oldWidget.room.id, false);
      }
      _lastNewestMsgKey = null;
      unawaited(_appState?.setConversationOpen(widget.room.id));
      _scrollToBottom(animate: false);
    }
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    if (_isCurrentlyTyping && _appState != null) {
      _appState!.emitTyping(widget.room.id, false);
    }
    _appState?.setConversationOpen(null);
    _chatCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final max = _scrollCtrl.position.maxScrollExtent;
      if (animate) {
        _scrollCtrl.animateTo(
          max,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollCtrl.jumpTo(max);
      }
    });
  }

  void _onTextChanged(AppState state, String val) {
    final hasText = val.trim().isNotEmpty;
    if (hasText && !_isCurrentlyTyping) {
      _isCurrentlyTyping = true;
      state.emitTyping(widget.room.id, true);
    }
    _typingTimer?.cancel();
    if (hasText) {
      _typingTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        _isCurrentlyTyping = false;
        state.emitTyping(widget.room.id, false);
      });
    } else if (_isCurrentlyTyping) {
      _isCurrentlyTyping = false;
      state.emitTyping(widget.room.id, false);
    }
  }

  Future<void> _send(AppState state, {String? overrideText, String type = 'text'}) async {
    if (_isSending) return;
    final text = (overrideText ?? _chatCtrl.text).trim();
    if (text.isEmpty) return;

    _typingTimer?.cancel();
    if (_isCurrentlyTyping) {
      _isCurrentlyTyping = false;
      state.emitTyping(widget.room.id, false);
    }
    if (overrideText == null) {
      _chatCtrl.clear();
    }

    setState(() => _isSending = true);
    try {
      await state.sendChatMessage(widget.room.id, text, type: type);
      _scrollToBottom();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _shareLatestPr(AppState state) async {
    final prs = state.personalRecords.values.toList();
    if (prs.isEmpty) {
      _showSnack('Log a weighted workout set first to record a PR.');
      return;
    }
    prs.sort((a, b) {
      final dateCmp = b.achievedAt.compareTo(a.achievedAt);
      return dateCmp != 0 ? dateCmp : b.maxWeight.compareTo(a.maxWeight);
    });
    final top = prs.first;
    final wStr = top.maxWeight == top.maxWeight.roundToDouble()
        ? top.maxWeight.round().toString()
        : top.maxWeight.toStringAsFixed(1);
    await _send(
      state,
      overrideText: 'New PR on ${top.exerciseName}: $wStr kg x ${top.maxReps} reps!',
      type: 'pr',
    );
  }

  Future<void> _shareLastWorkout(AppState state) async {
    if (state.workouts.isEmpty) {
      _showSnack('Log a workout first to share your session.');
      return;
    }
    final w = state.workouts.first;
    final volStr = w.totalVolume == w.totalVolume.roundToDouble()
        ? w.totalVolume.round().toString()
        : w.totalVolume.toStringAsFixed(1);
    final exList = w.exercises.isEmpty
        ? 'General session'
        : w.exercises
                .take(4)
                .map((e) => '${e.exerciseName} (${e.sets.length} sets)')
                .join(', ') +
            (w.exercises.length > 4 ? ' +${w.exercises.length - 4} more' : '');
    await _send(
      state,
      overrideText: '${w.title} • ${w.durationMinutes} min • $volStr kg volume\nExercises: $exList',
      type: 'workout',
    );
  }

  Future<void> _confirmDelete(AppState state, ChatMessageRecord msg) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Message?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: Text('Remove this message from #${widget.room.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.deleteOwnChatMessage(msg);
      _showSnack('Message deleted.');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final roomId = widget.room.id;
    final messages = state.messagesForRoom(roomId);
    final loadingInitial = state.isChatLoading(roomId) && messages.isEmpty;
    final loadingMore = state.isChatLoadingMore(roomId);
    final hasMore = state.chatHasMore(roomId);
    final roomError = state.chatErrorForRoom(roomId);
    final typingUsers = state
        .typingForRoom(roomId)
        .where((name) => name != state.currentUser?.name)
        .toList();

    final newestKey = messages.isEmpty
        ? null
        : (messages.last.remoteId ?? messages.last.localId);
    if (newestKey != null &&
        _lastNewestMsgKey != null &&
        newestKey != _lastNewestMsgKey) {
      _scrollToBottom();
    }
    _lastNewestMsgKey = newestKey;

    final currentUid = state.currentUser?.id ?? 'offline-guest';

    return Column(
      children: [
        if (roomError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: GrindErrorState(
              message: roomError,
              onRetry: state.isCloudUser && state.isOnline
                  ? () => state.loadChatRoomMessages(roomId)
                  : null,
            ),
          )
        else if (!state.isCloudUser)
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: GrindErrorState(
              message: 'Sign in to send messages.',
            ),
          ),
        Expanded(
          child: loadingInitial
              ? const GrindLoadingState(message: 'Loading channel history...')
              : messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: GrindEmptyState(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'No messages in #${widget.room.name}',
                          subtitle: widget.room.description,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: GrindColors.red,
                      onRefresh: () => state.loadChatRoomMessages(roomId),
                      child: ListView.builder(
                        controller: _scrollCtrl,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                        itemCount: messages.length + (hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (hasMore && index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Center(
                                child: TextButton.icon(
                                  onPressed: loadingMore
                                      ? null
                                      : () => state.loadOlderChatMessages(roomId),
                                  icon: loadingMore
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.history_rounded, size: 17),
                                  label: Text(
                                    loadingMore ? 'Loading older...' : 'Load older messages',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            );
                          }
                          final msg = messages[hasMore ? index - 1 : index];
                          final isMe = msg.senderId == currentUid;
                          return _buildBubble(context, state, msg, isMe);
                        },
                      ),
                    ),
        ),
        if (typingUsers.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            color: GrindColors.surfaceOf(context),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: GrindColors.red),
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
                      color: GrindColors.mutedOf(context),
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
            color: GrindColors.surfaceOf(context),
            border: Border(top: BorderSide(color: GrindColors.borderOf(context))),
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
                          size: 15,
                          color: GrindColors.amber,
                        ),
                        label: const Text(
                          'Share Latest PR',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            ),
                        ),
                        onPressed: state.isCloudUser ? () => _shareLatestPr(state) : null,
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(
                          Icons.fitness_center_rounded,
                          size: 15,
                          color: GrindColors.emerald,
                        ),
                        label: const Text(
                          'Share Last Workout',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            ),
                        ),
                        onPressed: state.isCloudUser ? () => _shareLastWorkout(state) : null,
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
                        enabled: state.isCloudUser,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onChanged: (val) => _onTextChanged(state, val),
                        onSubmitted: (_) => _send(state),
                        decoration: InputDecoration(
                          hintText: state.isCloudUser
                              ? 'Message #${widget.room.name}...'
                              : 'Sign in to send messages',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: GrindColors.red,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(50, 48),
                      ),
                      onPressed: state.isCloudUser && !_isSending ? () => _send(state) : null,
                      child: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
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

  Widget _buildBubble(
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
      bubbleBg = isWorkout ? GrindColors.forest : GrindColors.red;
      borderColor = msg.sendStatus == ChatSendStatus.failed
          ? GrindColors.amber
          : (isWorkout
              ? GrindColors.emerald.withValues(alpha: 0.55)
              : (isPr ? GrindColors.amber.withValues(alpha: 0.65) : null));
    } else if (isPr) {
      bubbleBg = GrindColors.amber.withValues(alpha: 0.14);
      borderColor = GrindColors.amber.withValues(alpha: 0.5);
    } else if (isWorkout) {
      bubbleBg = GrindColors.emerald.withValues(alpha: 0.12);
      borderColor = GrindColors.emerald.withValues(alpha: 0.5);
    } else {
      bubbleBg = GrindColors.cardOf(context);
      borderColor = GrindColors.borderOf(context);
    }

    final textColor = isMe ? Colors.white : Theme.of(context).colorScheme.onSurface;
    final subColor = isMe ? Colors.white.withValues(alpha: 0.82) : GrindColors.mutedOf(context);
    final dt = msg.createdAt.toLocal();
    final timeStr = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    final bubble = Container(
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
        border: borderColor != null ? Border.all(color: borderColor, width: 1.2) : null,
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
                GrindStatusBadge(
                  label: 'PR',
                  icon: Icons.emoji_events_rounded,
                  color: isMe ? Colors.white : GrindColors.amber,
                  compact: true,
                ),
              ] else if (isWorkout) ...[
                const SizedBox(width: 6),
                GrindStatusBadge(
                  label: 'WORKOUT',
                  icon: Icons.fitness_center_rounded,
                  color: isMe ? Colors.white : GrindColors.emerald,
                  compact: true,
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Text(msg.message, style: TextStyle(fontSize: 14, color: textColor, height: 1.35)),
          if (isMe && msg.sendStatus == ChatSendStatus.failed && (msg.errorMessage ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              msg.errorMessage!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(timeStr, style: TextStyle(fontSize: 10, color: subColor)),
              if (isMe) ...[
                const SizedBox(width: 6),
                if (msg.sendStatus == ChatSendStatus.sending)
                  Icon(Icons.schedule_rounded, size: 12, color: subColor)
                else if (msg.sendStatus == ChatSendStatus.sent)
                  Icon(Icons.done_all_rounded, size: 13, color: subColor)
                else
                  InkWell(
                    onTap: () => state.retryChatMessage(msg),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: GrindColors.amber.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh_rounded, size: 11, color: Colors.white),
                          SizedBox(width: 3),
                          Text(
                            'Failed • Retry',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _confirmDelete(state, msg),
                  child: Icon(Icons.delete_outline_rounded, size: 14, color: subColor),
                ),
              ] else ...[
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'Message safety options',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(Icons.more_horiz_rounded, size: 15, color: subColor),
                  onSelected: (action) {
                    if (action == 'report') {
                      unawaited(
                        showReportContentDialog(
                          context,
                          state: state,
                          targetType: 'chat_message',
                          targetId: msg.remoteId ?? msg.localId,
                          targetAuthorId: msg.senderId,
                          targetAuthorName: msg.senderName,
                          contentPreview: msg.message,
                        ),
                      );
                    } else if (action == 'block' && msg.senderId.isNotEmpty) {
                      unawaited(
                        confirmBlockUserDialog(
                          context,
                          state: state,
                          userId: msg.senderId,
                          userName: msg.senderName,
                        ),
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<String>(
                      value: 'report',
                      child: Row(
                        children: [
                          Icon(Icons.flag_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Report Message'),
                        ],
                      ),
                    ),
                    if (msg.senderId.isNotEmpty)
                      const PopupMenuItem<String>(
                        value: 'block',
                        child: Row(
                          children: [
                            Icon(Icons.block_rounded,
                                size: 18, color: GrindColors.red),
                            SizedBox(width: 8),
                            Text('Block Athlete'),
                          ],
                        ),
                      ),
                  ],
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
          maxWidth: (MediaQuery.sizeOf(context).width * 0.78).clamp(240.0, 520.0),
        ),
        child: isMe
            ? GestureDetector(onLongPress: () => _confirmDelete(state, msg), child: bubble)
            : bubble,
      ),
    );
  }
}

/// Opens the directory with a prefilled message. Sending remains an explicit action.
void openShareToUsers(BuildContext context, String summary) {
  final draft = summary.characters.length > 740
      ? '${summary.characters.take(736)}…'
      : summary;
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => Scaffold(
      appBar: AppBar(title: const Text('Send to users')),
      body: ChatUsersList(draft: draft),
    ),
  ));
}

/// Opens a chat room (channel or private chat) directly, e.g. from search.
void openChatRoom(BuildContext context, ChatRoomInfo room) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => _ChatConversationScaffold(room: room),
  ));
}

class ChatUsersList extends StatefulWidget {
  const ChatUsersList({super.key, this.draft});

  final String? draft;

  @override
  State<ChatUsersList> createState() => _ChatUsersListState();
}

class _ChatUsersListState extends State<ChatUsersList> {
  final _users = <({String id, String name})>[];
  String _search = '';
  String? _next;
  bool _loading = true;
  bool _failed = false;
  Timer? _debounce;
  int _request = 0;
  String? _viewer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.watch<AppState>();
    final viewer = state.isCloudUser ? state.currentUser?.id : null;
    if (viewer == _viewer) return;
    _viewer = viewer;
    _users.clear();
    _next = null;
    _request++;
    if (viewer != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _viewer == viewer) unawaited(_load());
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
      if (!append) {
        _users.clear();
        _next = null;
      }
    });
    try {
      final page = await ApiService.instance.fetchChatUsers(
        after: append ? _next : null,
        search: _search.trim(),
      );
      if (!mounted || request != _request) return;
      setState(() {
        for (final row in (page['users'] as List? ?? const [])) {
          if (row case {'_id': final String id, 'name': final String name}) {
            if (!_users.any((user) => user.id == id)) {
              _users.add((id: id, name: name));
            }
          }
        }
        _next = page['next'] as String?;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.isCloudUser) {
      return const Center(child: Text('Sign in to find and message users.'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(GrindLayout.gutter(context)).add(EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom)),
        itemCount: _users.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.draft != null && widget.draft!.trim().isNotEmpty)
                  GrindSurfaceCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.outbox_outlined,
                              size: 16, color: GrindColors.mutedOf(context)),
                          const SizedBox(width: 6),
                          Text('Message preview',
                              style: GrindText.caption(context)),
                        ]),
                        const SizedBox(height: 6),
                        Text(
                          widget.draft!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: GrindText.body(context, size: 13),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    maxLength: 80,
                    decoration: const InputDecoration(
                      hintText: 'Find users by name',
                      prefixIcon: Icon(Icons.search_rounded),
                      counterText: '',
                    ),
                    onChanged: (value) {
                      _search = value;
                      _request++;
                      _debounce?.cancel();
                      _debounce = Timer(
                        const Duration(milliseconds: 250),
                        () => unawaited(_load()),
                      );
                    },
                  ),
                ),
              ],
            );
          }
          if (index <= _users.length) {
            final user = _users[index - 1];
            if (state.blockedUserIds.contains(user.id)) {
              return const SizedBox.shrink();
            }
            return ListTile(
              leading: CircleAvatar(child: Text(user.name.trim().isEmpty
                  ? '?'
                  : user.name.trim().characters.first.toUpperCase())),
              title: Text(user.name),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                final ids = [state.currentUser!.id, user.id]..sort();
                final room = ChatRoomInfo(
                  id: 'dm:${ids.join(':')}',
                  name: user.name,
                  description: 'Private chat',
                );
                Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) =>
                      _ChatConversationScaffold(room: room, draft: widget.draft),
                ));
              },
            );
          }
          if (_loading) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (_failed && _users.isEmpty) {
            return GrindEmptyState(
              icon: state.isOnline
                  ? Icons.person_search_outlined
                  : Icons.cloud_off_outlined,
              title: 'Couldn’t load users',
              subtitle: state.isOnline
                  ? 'The user directory didn’t respond. Try again in a moment.'
                  : 'You’re offline. Connect to find people to message.',
              actionLabel: 'Retry',
              onAction: _load,
            );
          }
          if (_failed || _next != null) {
            return TextButton.icon(
              onPressed: () => _load(append: _next != null),
              icon: Icon(_failed ? Icons.refresh_rounded : Icons.expand_more_rounded),
              label: Text(_failed ? 'Couldn’t load more. Retry' : 'Load more'),
            );
          }
          return _users.isEmpty
              ? GrindEmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No users found',
                  subtitle: _search.trim().isEmpty
                      ? 'No one else is in the directory yet.'
                      : 'No one matches “${_search.trim()}”.',
                )
              : const SizedBox.shrink();
        },
      ),
    );
  }
}
