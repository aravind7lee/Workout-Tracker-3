import '../widgets/grind_photo.dart';
import '../widgets/pull_to_load.dart';
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final FocusNode _postFocus = FocusNode();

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
    _postFocus.dispose();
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
      builder: (ctx) => GlassAlert(
        title: const Text('Delete Post?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content:
            const Text('Are you sure you want to remove this community post?'),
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

  Future<void> _handleToggleLike(
      AppState state, CommunityPostRecord post) async {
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

    showGlassSheet<void>(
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
                    await ApiService.instance
                        .commentOnPost(latestPost.remoteId!, text);
                    commentCtrl.clear();
                    await state.loadCommunityPosts();
                  } catch (e) {
                    if (mounted) {
                      _showSnack('Comment failed: ${_cleanError(e)}');
                    }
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
                              color: GrindColors.mutedOf(ctx)
                                  .withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Comments (${latestPost.comments.length})',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800),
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
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Text(
                                                _formatRelativeTime(
                                                    c.createdAt),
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
                                                          targetAuthorId:
                                                              c.authorId,
                                                          targetAuthorName:
                                                              c.authorName,
                                                          contentPreview:
                                                              c.content,
                                                        ),
                                                      );
                                                    } else if (action ==
                                                            'block' &&
                                                        c.authorId.isNotEmpty) {
                                                      unawaited(
                                                        confirmBlockUserDialog(
                                                          ctx,
                                                          state: state,
                                                          userId: c.authorId,
                                                          userName:
                                                              c.authorName,
                                                        ),
                                                      );
                                                    }
                                                  },
                                                  itemBuilder: (_) => [
                                                    const PopupMenuItem<String>(
                                                      value: 'report',
                                                      child: Text(
                                                          'Report Comment'),
                                                    ),
                                                    if (c.authorId.isNotEmpty)
                                                      const PopupMenuItem<
                                                          String>(
                                                        value: 'block',
                                                        child: Text(
                                                            'Block Athlete'),
                                                      ),
                                                  ],
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(c.content,
                                              style: const TextStyle(
                                                  fontSize: 14)),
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
                                      hintText: 'Write a comment...'),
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
      ..showSnackBar(GrindMessage(
          content: Text(message), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final unreadChannels = state.unreadChannelCount;
    final unreadDirect = state.unreadDirectCount;
    Widget badged(IconData icon, int count) => Badge(
          isLabelVisible: count > 0,
          backgroundColor: GrindColors.red,
          label: Text(count > 99 ? '99+' : '$count'),
          child: Icon(icon, size: 18),
        );

    final tabBar = GrindTabSelection(
        controller: _tabController,
        child: TabBar(
          controller: _tabController,
          indicatorColor: GrindColors.red,
          indicatorWeight: 3,
          labelColor: Theme.of(context).colorScheme.onSurface,
          unselectedLabelColor: GrindColors.mutedOf(context),
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: [
            Tab(
                icon: badged(Icons.forum_rounded, unreadChannels),
                text: 'Channels'),
            const Tab(
                icon: Icon(Icons.dynamic_feed_rounded, size: 18), text: 'Feed'),
            Tab(
                icon: badged(Icons.people_outline_rounded, unreadDirect),
                text: 'Users'),
          ],
        ));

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
            padding: EdgeInsets.fromLTRB(GrindLayout.gutter(context), 10,
                GrindLayout.gutter(context), 0),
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
          if (state.isCloudUser && MediaQuery.sizeOf(context).width >= 370)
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
        color: GrindColors.neutralMark,
        compact: true,
      );
    }
    if (state.socketConnected) {
      return GrindStatusBadge(
        label: 'Live • ${state.onlineAthletes} Online',
        icon: Icons.circle,
        color: GrindColors.neutralMark,
        compact: true,
      );
    }
    return const GrindStatusBadge(
      label: 'Offline Cached',
      icon: Icons.cloud_off_rounded,
      color: GrindColors.neutralMark,
      compact: true,
    );
  }

  Widget _buildChannelsTab(BuildContext context, AppState state) {
    return LayoutBuilder(builder: (context, constraints) {
      final splitView = constraints.maxWidth >= 760;
      final list =
          _buildConversationListPane(context, state, isTabletSplit: splitView);
      if (!splitView) return GrindPageContainer(child: list);

      final activeRoom = state.chatRooms.firstWhere(
        (room) => room.id == state.activeChatRoom,
        orElse: () => state.chatRooms.first,
      );
      return Row(
        children: [
          SizedBox(width: 320, child: list),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(
            child: _ChatConversationBody(
              key: ValueKey('split_${activeRoom.id}'),
              room: activeRoom,
            ),
          ),
        ],
      );
    });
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

    return PullToLoad(
      onRefresh: () async {
        await state.loadChatRooms();
        await state.loadChatRoomMessages(state.activeChatRoom);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            gutter, 12, gutter, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (!state.isCloudUser) ...[
            const GrindErrorState(
              message: 'Sign in to message users and join channels.',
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
            GrindEmptyState(
              icon: Icons.search_off_rounded,
              title: 'No matching channel',
              subtitle:
                  'Try clearing the search query to see all gym channels.',
              actionLabel: 'Clear search',
              onAction: () => setState(_channelSearchCtrl.clear),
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
                  accentBorderColor:
                      selected ? GrindColors.red.withValues(alpha: 0.65) : null,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      if (room.id.startsWith('dm:'))
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: (selected
                                    ? GrindColors.red
                                    : GrindColors.neutralMark)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            _iconForRoom(room.id),
                            color: selected
                                ? GrindColors.red
                                : GrindColors.neutralMark,
                            size: 22,
                          ),
                        )
                      else
                        GrindPhotoThumb(GrindPhoto.forRoom(room.id), size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    room.id.startsWith('dm:')
                                        ? room.name
                                        : '# ${room.name}',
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
                                fontWeight: latest != null
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (unread > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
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
            .where((p) =>
                p.category.toLowerCase() == _selectedFeedCategory.toLowerCase())
            .toList();
    final gutter = GrindLayout.gutter(context);

    return PullToLoad(
      onRefresh: state.loadCommunityPosts,
      child: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              gutter, 12, gutter, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrivacyLegalScreen(),
                ),
              ),
              child: GrindSurfaceCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                accentBorderColor:
                    GrindColors.neutralMark.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: GrindColors.neutralMark,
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
                            color: GrindColors.neutralMark,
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
                    focusNode: _postFocus,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      hintText:
                          'Share a PR, training tip, meal win, or progress update...',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children:
                          _feedCategories.where((c) => c != 'All').map((cat) {
                        final selected = _postCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(cat),
                            selected: selected,
                            onSelected: GrindHaptics.choice(
                                () => setState(() => _postCategory = cat)),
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
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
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
                      onSelected: GrindHaptics.choice(
                          () => setState(() => _selectedFeedCategory = cat)),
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
                onRetry: state.isCloudUser && state.isOnline
                    ? state.loadCommunityPosts
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            if (state.communityLoading && filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: GrindSkeletonState(
                    label: 'Loading community feed...',
                    layout: GrindSkeletonLayout.community),
              )
            else if (filtered.isEmpty)
              GrindEmptyState(
                icon: Icons.article_outlined,
                title: _selectedFeedCategory == 'All'
                    ? 'No community posts yet'
                    : 'No posts in $_selectedFeedCategory',
                subtitle: _selectedFeedCategory == 'All'
                    ? 'Share a win, a question or today’s session.'
                    : 'Nothing in this topic yet.',
                actionLabel: _selectedFeedCategory == 'All'
                    ? 'Write the first post'
                    : 'Show all posts',
                onAction: () {
                  if (_selectedFeedCategory == 'All') {
                    _postFocus.requestFocus();
                  } else {
                    setState(() => _selectedFeedCategory = 'All');
                  }
                },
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
    final isLiking =
        post.remoteId != null && _likingPostIds.contains(post.remoteId);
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
                  style: const TextStyle(
                      color: GrindColors.red, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.authorName,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(_formatRelativeTime(post.createdAt),
                        style: GrindText.caption(context)),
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
                  color: GrindColors.neutralMark,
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
                          color: post.likedByMe
                              ? GrindColors.red
                              : GrindColors.mutedOf(context),
                        ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.likesCount}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: post.likedByMe
                              ? GrindColors.red
                              : GrindColors.mutedOf(context),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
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
    final connected = context.select<AppState, bool>((s) => s.socketConnected);
    final online = context.select<AppState, int>((s) => s.onlineAthletes);
    final typing = context.select<AppState, int>((s) => s
        .typingForRoom(room.id)
        .where((name) => name != s.currentUser?.name)
        .length);
    final isDirect = room.id.startsWith('dm:');
    final subtitle = typing > 0
        ? 'typing…'
        : !connected
            ? 'Connecting…'
            : isDirect
                ? 'Messages disappear after 14 days'
                : '$online online';
    return Scaffold(
      backgroundColor: _ChatPalette.wallpaper(context),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            _ChatAvatar(
              name: room.name,
              icon: isDirect ? null : _ChatPalette.iconForRoom(room.id),
              radius: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isDirect ? room.name : '# ${room.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: typing > 0
                          ? GrindColors.neutralMark
                          : GrindColors.mutedOf(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: () =>
                context.read<AppState>().loadChatRoomMessages(room.id),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _ChatConversationBody(room: room, draft: draft),
    );
  }
}

/// Colours and helpers shared by the conversation view.
abstract final class _ChatPalette {
  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  static Color wallpaper(BuildContext c) =>
      _dark(c) ? GrindColors.darkBg : GrindColors.lightBg;
  static Color mine(BuildContext c) =>
      _dark(c) ? GrindColors.darkCardElevated : GrindColors.lightCardElevated;
  static Color theirs(BuildContext c) =>
      _dark(c) ? GrindColors.darkSurface : GrindColors.lightCard;
  static Color text(BuildContext c) =>
      _dark(c) ? const Color(0xFFF3EFEC) : const Color(0xFF161412);
  static Color meta(BuildContext c, bool mine) => _dark(c)
      ? Colors.white.withValues(alpha: mine ? .72 : .55)
      : Colors.black.withValues(alpha: .5);

  static IconData iconForRoom(String id) => switch (id) {
        'prs' => Icons.emoji_events_rounded,
        'nutrition' => Icons.restaurant_rounded,
        'form-check' => Icons.video_camera_front_rounded,
        _ => Icons.forum_rounded,
      };
}

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.name, this.icon, this.radius = 22});

  final String name;
  final IconData? icon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final color = GrindColors.mutedOf(context);
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: .18),
      child: icon != null
          ? Icon(icon, color: color, size: radius)
          : Text(
              trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: radius * .85,
              ),
            ),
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
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _chatCtrl.text = widget.draft ?? '';
    _hasText = _chatCtrl.text.trim().isNotEmpty;
    _appState = context.read<AppState>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = _appState!;
      if (widget.room.id.startsWith('dm:')) {
        s.rememberConversationPeer(widget.room.id, widget.room.name);
      }
      unawaited(s.setConversationOpen(widget.room.id));
      unawaited(s.loadChatRoomMessages(widget.room.id));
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
      unawaited(_appState?.setConversationOpen(widget.room.id));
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

  /// The list is reversed, so offset 0 is the newest message.
  void _scrollToBottom() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _onTextChanged(AppState state, String val) {
    final hasText = val.trim().isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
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

  Future<void> _send(AppState state,
      {String? overrideText, String type = 'text'}) async {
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
      _hasText = false;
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
      overrideText:
          'New PR on ${top.exerciseName}: $wStr kg x ${top.maxReps} reps!',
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
      overrideText:
          '${w.title} • ${w.durationMinutes} min • $volStr kg volume\nExercises: $exList',
      type: 'workout',
    );
  }

  Future<void> _openAttachments(AppState state) async {
    final action = await showGlassSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            children: [
              for (final (id, icon, label, color) in [
                (
                  'pr',
                  Icons.emoji_events_rounded,
                  'Latest PR',
                  GrindColors.neutralMark
                ),
                (
                  'workout',
                  Icons.fitness_center_rounded,
                  'Last workout',
                  GrindColors.neutralMark
                ),
              ])
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(GrindRadii.card),
                    onTap: () => Navigator.pop(sheet, id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: color,
                            child: Icon(icon, color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 8),
                          Text(label,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'pr') {
      await _shareLatestPr(state);
    } else {
      await _shareLastWorkout(state);
    }
  }

  Future<void> _confirmDelete(AppState state, ChatMessageRecord msg) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlert(
        title: const Text('Delete message?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('It will be removed for everyone in this chat.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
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

  Future<void> _messageActions(
      AppState state, ChatMessageRecord msg, bool isMe) async {
    GrindHaptics.selection();
    final action = await showGlassSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy'),
              onTap: () => Navigator.pop(sheet, 'copy'),
            ),
            if (isMe && msg.sendStatus == ChatSendStatus.failed)
              ListTile(
                leading: const Icon(Icons.refresh_rounded),
                title: const Text('Retry sending'),
                onTap: () => Navigator.pop(sheet, 'retry'),
              ),
            if (isMe)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: GrindColors.red),
                title: const Text('Delete'),
                onTap: () => Navigator.pop(sheet, 'delete'),
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report message'),
                onTap: () => Navigator.pop(sheet, 'report'),
              ),
              if (msg.senderId.isNotEmpty)
                ListTile(
                  leading:
                      const Icon(Icons.block_rounded, color: GrindColors.red),
                  title: Text('Block ${msg.senderName}'),
                  onTap: () => Navigator.pop(sheet, 'block'),
                ),
            ],
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: msg.message));
        _showSnack('Message copied.');
      case 'retry':
        await state.retryChatMessage(msg);
      case 'delete':
        await _confirmDelete(state, msg);
      case 'report':
        if (!mounted) return;
        await showReportContentDialog(
          context,
          state: state,
          targetType: 'chat_message',
          targetId: msg.remoteId ?? msg.localId,
          targetAuthorId: msg.senderId,
          targetAuthorName: msg.senderName,
          contentPreview: msg.message,
        );
      case 'block':
        if (!mounted) return;
        await confirmBlockUserDialog(
          context,
          state: state,
          userId: msg.senderId,
          userName: msg.senderName,
        );
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(GrindMessage(content: Text(msg)));
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dayLabel(BuildContext context, DateTime day) {
    final now = DateTime.now();
    if (_sameDay(day, now)) return 'Today';
    if (_sameDay(day, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    final l10n = MaterialLocalizations.of(context);
    return now.difference(day).inDays < 7
        ? l10n.formatFullDate(day).split(',').first
        : l10n.formatMediumDate(day);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final roomId = widget.room.id;
    final isDirect = roomId.startsWith('dm:');
    final messages = state.messagesForRoom(roomId);
    final loadingInitial = state.isChatLoading(roomId) && messages.isEmpty;
    final loadingMore = state.isChatLoadingMore(roomId);
    final hasMore = state.chatHasMore(roomId);
    final roomError = state.chatErrorForRoom(roomId);
    final currentUid = state.currentUser?.id ?? 'offline-guest';
    final bubbleMax =
        (MediaQuery.sizeOf(context).width * 0.8).clamp(220.0, 520.0);

    // Newest first for a reversed list: the view opens at the latest message
    // without a jump, like a messaging app.
    final items = <Widget>[];
    for (var i = messages.length - 1; i >= 0; i--) {
      final msg = messages[i];
      final older = i > 0 ? messages[i - 1] : null;
      final newer = i < messages.length - 1 ? messages[i + 1] : null;
      final isMe = msg.senderId == currentUid;
      final local = msg.createdAt.toLocal();
      final startsGroup = older == null ||
          older.senderId != msg.senderId ||
          !_sameDay(older.createdAt.toLocal(), local) ||
          local.difference(older.createdAt.toLocal()).inMinutes > 5;
      final endsGroup = newer == null ||
          newer.senderId != msg.senderId ||
          newer.createdAt.toLocal().difference(local).inMinutes > 5;
      items.add(_ChatBubble(
        key: ValueKey(msg.remoteId ?? msg.localId),
        message: msg,
        isMe: isMe,
        showSender: !isDirect && !isMe && startsGroup,
        tail: startsGroup,
        gapBelow: endsGroup ? 8 : 2,
        maxWidth: bubbleMax,
        onLongPress: () => _messageActions(state, msg, isMe),
        onRetry: () => state.retryChatMessage(msg),
      ));
      if (older == null || !_sameDay(older.createdAt.toLocal(), local)) {
        items.add(_DayChip(label: _dayLabel(context, local)));
      }
    }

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
            child: GrindErrorState(message: 'Sign in to send messages.'),
          ),
        Expanded(
          child: loadingInitial
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: GrindSkeletonState(
                      label: 'Loading messages…',
                      layout: GrindSkeletonLayout.messages))
              : messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _EmptyChat(
                          isDirect: isDirect,
                          name: widget.room.name,
                          description: widget.room.description,
                        ),
                      ),
                    )
                  : NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (hasMore &&
                            !loadingMore &&
                            n.metrics.extentAfter < 300) {
                          state.loadOlderChatMessages(roomId);
                        }
                        return false;
                      },
                      child: ListView.builder(
                        controller: _scrollCtrl,
                        reverse: true,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                        itemCount: items.length + (hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index < items.length) return items[index];
                          return Padding(
                            padding: const EdgeInsets.all(8),
                            child: loadingMore
                                ? const GrindSkeletonState(
                                    label: 'Loading earlier messages…',
                                    layout: GrindSkeletonLayout.olderMessages,
                                  )
                                : TextButton(
                                    onPressed: state.isOnline
                                        ? () =>
                                            state.loadOlderChatMessages(roomId)
                                        : null,
                                    child: Text(state.isOnline
                                        ? 'Load earlier messages'
                                        : 'Earlier messages unavailable offline'),
                                  ),
                          );
                        },
                      ),
                    ),
        ),
        _ChatComposer(
          controller: _chatCtrl,
          enabled: state.isCloudUser,
          sending: _isSending,
          hasText: _hasText,
          hint: state.isCloudUser ? 'Message' : 'Sign in to send messages',
          onChanged: (val) => _onTextChanged(state, val),
          onSend: () => _send(state),
          onAttach: () => _openAttachments(state),
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1F1D1C) : Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: GrindColors.mutedOf(context),
          ),
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({
    required this.isDirect,
    required this.name,
    required this.description,
  });

  final bool isDirect;
  final String name;
  final String description;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1F1D1C) : Colors.white,
        borderRadius: BorderRadius.circular(GrindRadii.card),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isDirect ? Icons.lock_clock_outlined : Icons.forum_outlined,
            color: GrindColors.neutralMark,
            size: 30,
          ),
          const SizedBox(height: 10),
          Text(
            isDirect ? 'Say hi to $name' : 'No messages in #$name yet',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            isDirect
                ? 'Messages in this private chat disappear after 14 days.'
                : description,
            textAlign: TextAlign.center,
            style: GrindText.caption(context),
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.showSender,
    required this.tail,
    required this.gapBelow,
    required this.maxWidth,
    required this.onLongPress,
    required this.onRetry,
  });

  final ChatMessageRecord message;
  final bool isMe;
  final bool showSender;
  final bool tail;
  final double gapBelow;
  final double maxWidth;
  final VoidCallback onLongPress;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final msg = message;
    final isPr = msg.messageType == 'pr';
    final isWorkout = msg.messageType == 'workout';
    final failed = isMe && msg.sendStatus == ChatSendStatus.failed;
    final bg = isMe ? _ChatPalette.mine(context) : _ChatPalette.theirs(context);
    final meta = _ChatPalette.meta(context, isMe);
    final local = msg.createdAt.toLocal();
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    const r = Radius.circular(14);
    const sharp = Radius.circular(3);
    final radius = BorderRadius.only(
      topLeft: !isMe && tail ? sharp : r,
      topRight: isMe && tail ? sharp : r,
      bottomLeft: r,
      bottomRight: r,
    );

    final status = !isMe
        ? null
        : switch (msg.sendStatus) {
            ChatSendStatus.sending =>
              Icon(Icons.schedule_rounded, size: 13, color: meta),
            ChatSendStatus.sent => const Icon(Icons.done_all_rounded,
                size: 15, color: GrindColors.neutralMark),
            ChatSendStatus.failed => const Icon(Icons.error_outline_rounded,
                size: 14, color: GrindColors.neutralMark),
          };
    final metaRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(time, style: TextStyle(fontSize: 11, color: meta)),
        if (status != null) ...[const SizedBox(width: 3), status],
      ],
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSender)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              msg.senderName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: GrindColors.mutedOf(context),
              ),
            ),
          ),
        if (isPr || isWorkout)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isPr
                  ? GrindColors.accentTintOf(context)
                  : GrindColors.cardOf(context),
              borderRadius: BorderRadius.circular(GrindRadii.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isPr
                      ? Icons.emoji_events_rounded
                      : Icons.fitness_center_rounded,
                  size: 15,
                  color: isPr
                      ? GrindColors.redTextOf(context)
                      : GrindColors.mutedOf(context),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isPr ? 'Personal record' : 'Workout',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _ChatPalette.text(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        // Time sits on the last line when it fits, as in messaging apps.
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(
              msg.message,
              style: TextStyle(
                fontSize: 15,
                height: 1.3,
                color: _ChatPalette.text(context),
              ),
            ),
            Padding(padding: const EdgeInsets.only(top: 4), child: metaRow),
          ],
        ),
        if (failed)
          GestureDetector(
            onTap: onRetry,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Not sent · tap to retry',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? GrindColors.neutralMark
                      : GrindColors.lightMuted,
                ),
              ),
            ),
          ),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(bottom: gapBelow),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Semantics(
            label: '${isMe ? 'You' : msg.senderName}, $time',
            child: GestureDetector(
              onLongPress: onLongPress,
              onTap: failed ? onRetry : null,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: radius,
                  boxShadow: Theme.of(context).brightness == Brightness.dark
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 1,
                            offset: Offset(0, 1),
                          ),
                        ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  child: body,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.enabled,
    required this.sending,
    required this.hasText,
    required this.hint,
    required this.onChanged,
    required this.onSend,
    required this.onAttach,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool sending;
  final bool hasText;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final field = dark ? GrindColors.darkSurface : GrindColors.lightCard;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                decoration: BoxDecoration(
                  color: field,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Share a PR or workout',
                      onPressed: enabled ? onAttach : null,
                      icon: Icon(Icons.add_circle_outline_rounded,
                          color: GrindColors.mutedOf(context)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        enabled: enabled,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        keyboardType: TextInputType.multiline,
                        onChanged: onChanged,
                        style: TextStyle(
                            fontSize: 16, color: _ChatPalette.text(context)),
                        decoration: InputDecoration(
                          hintText: hint,
                          filled: false,
                          isCollapsed: true,
                          contentPadding:
                              const EdgeInsets.fromLTRB(0, 14, 12, 14),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              label: 'Send message',
              child: Material(
                color: GrindColors.red,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: enabled && hasText && !sending ? onSend : null,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: sending
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(
                            Icons.send_rounded,
                            color: Colors.white
                                .withValues(alpha: hasText ? 1 : .6),
                            size: 21,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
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
    if (!append) unawaited(context.read<AppState>().loadConversations());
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

  void _openChat(AppState state, String peerId, String peerName) {
    final room = ChatRoomInfo(
      id: state.directRoomWith(peerId),
      name: peerName,
      description: 'Private chat',
    );
    state.rememberConversationPeer(room.id, peerName);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          _ChatConversationScaffold(room: room, draft: widget.draft),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.isCloudUser) {
      return const Center(child: Text('Sign in to find and message users.'));
    }
    return PullToLoad(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(GrindLayout.gutter(context))
            .add(EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom)),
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
                if (_search.trim().isEmpty &&
                    state.conversations.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                    child: Text('RECENT CHATS',
                        style: GrindText.eyebrow(GrindColors.mutedOf(context))),
                  ),
                  for (final chat in state.conversations)
                    _UserChatRow(
                      name: chat.peerName,
                      preview: chat.lastFromMe
                          ? 'You: ${chat.lastMessage}'
                          : chat.lastMessage,
                      time: chat.lastAt,
                      unread: state.unreadCountForRoom(chat.room),
                      onTap: () => _openChat(state, chat.peerId, chat.peerName),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                    child: Text('ALL USERS',
                        style: GrindText.eyebrow(GrindColors.mutedOf(context))),
                  ),
                ],
              ],
            );
          }
          if (index <= _users.length) {
            final user = _users[index - 1];
            if (state.blockedUserIds.contains(user.id)) {
              return const SizedBox.shrink();
            }
            final room = state.directRoomWith(user.id);
            final chat = state.conversationFor(room);
            return _UserChatRow(
              name: user.name,
              preview: chat == null
                  ? 'Tap to start a private chat'
                  : chat.lastFromMe
                      ? 'You: ${chat.lastMessage}'
                      : chat.lastMessage,
              time: chat?.lastAt,
              unread: state.unreadCountForRoom(room),
              onTap: () => _openChat(state, user.id, user.name),
            );
          }
          if (_loading) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: GrindSkeletonState(
                  label: 'Loading conversations',
                  layout: GrindSkeletonLayout.conversations),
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
              icon: Icon(
                  _failed ? Icons.refresh_rounded : Icons.expand_more_rounded),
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

/// One person in the Users tab: avatar, name, latest message and unread
/// count, laid out like a messaging app's chat list.
class _UserChatRow extends StatelessWidget {
  const _UserChatRow({
    required this.name,
    required this.preview,
    required this.time,
    required this.unread,
    required this.onTap,
  });

  final String name;
  final String preview;
  final DateTime? time;
  final int unread;
  final VoidCallback onTap;

  String _when(BuildContext context, DateTime at) {
    final local = at.toLocal();
    final now = DateTime.now();
    final l10n = MaterialLocalizations.of(context);
    if (DateUtils.isSameDay(local, now)) {
      return l10n.formatTimeOfDay(TimeOfDay.fromDateTime(local),
          alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    }
    if (DateUtils.isSameDay(local, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return l10n.formatShortDate(local);
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = unread > 0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(GrindRadii.card),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Row(
          children: [
            _ChatAvatar(name: name, radius: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (time != null)
                        Text(
                          _when(context, time!),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                hasUnread ? FontWeight.w800 : FontWeight.w500,
                            color: hasUnread
                                ? GrindColors.neutralMark
                                : GrindColors.mutedOf(context),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                hasUnread ? FontWeight.w700 : FontWeight.w500,
                            color: hasUnread
                                ? GrindColors.textOf(context)
                                : GrindColors.mutedOf(context),
                          ),
                        ),
                      ),
                      if (hasUnread) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints:
                              const BoxConstraints(minWidth: 22, minHeight: 22),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: GrindColors.neutralMark,
                            borderRadius: BorderRadius.all(Radius.circular(11)),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
