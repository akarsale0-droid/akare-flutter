import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'services.dart';

const moderationTeal = Color(0xff087f70);
const moderationInk = Color(0xff173f38);

class CommentModerationPage extends StatefulWidget {
  const CommentModerationPage({super.key});

  @override
  State<CommentModerationPage> createState() => _CommentModerationPageState();
}

class _CommentModerationPageState extends State<CommentModerationPage> {
  List<PropertyComment> comments = const [];
  List<AdminPropertyLike> likes = const [];
  List<Property> properties = const [];
  bool loading = true;
  String? error;
  String? likesError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
      likesError = null;
    });
    try {
      final result = await Future.wait([
        fetchAdminComments(),
        fetchProperties(includeUnpublished: true),
      ]);
      comments = result[0] as List<PropertyComment>;
      properties = result[1] as List<Property>;
      try {
        likes = await fetchAdminPropertyLikes();
      } catch (e) {
        likes = const [];
        likesError = e.toString();
      }
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  String propertyTitle(String id) =>
      properties
          .cast<Property?>()
          .firstWhere((p) => p?.id == id, orElse: () => null)
          ?.title ??
      'منشور غير معروف';

  Future<void> _setCommentStatus(PropertyComment item, String status) async {
    try {
      await updateCommentStatus(item.id, status);
      await _load();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _deleteComment(PropertyComment item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف التعليق'),
        content: const Text('سيُحذف التعليق نهائيًا. هل تريد المتابعة؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await deleteCommentAsAdmin(item.id);
      await _load();
    } catch (e) {
      _showError(e.toString());
    }
  }

  void _showError(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('التعليقات والإعجابات'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'التعليقات'),
            Tab(text: 'الإعجابات'),
          ],
        ),
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: moderationTeal),
            )
          : error != null
          ? _EmptyModeration(
              title: 'تعذر تحميل البيانات',
              message: error!,
              action: TextButton(
                onPressed: _load,
                child: const Text('إعادة المحاولة'),
              ),
            )
          : TabBarView(children: [_commentsList(), _likesList()]),
    ),
  );

  Widget _commentsList() {
    if (comments.isEmpty) {
      return const _EmptyModeration(
        title: 'لا توجد تعليقات',
        message: 'ستظهر التعليقات هنا عند إضافتها على المنشورات.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: comments.length,
        itemBuilder: (_, index) {
          final item = comments[index];
          return Card(
            child: ListTile(
              isThreeLine: true,
              leading: Icon(
                item.status == 'visible'
                    ? Icons.comment_outlined
                    : Icons.visibility_off_outlined,
                color: item.status == 'visible'
                    ? moderationTeal
                    : Colors.orange,
              ),
              title: Text(item.body),
              subtitle: Text(
                '${propertyTitle(item.propertyId)}\nالحالة: ${_commentStatusLabel(item.status)}',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'delete') _deleteComment(item);
                  if (value == 'visible' ||
                      value == 'hidden' ||
                      value == 'removed') {
                    _setCommentStatus(item, value);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'visible',
                    child: Text('إظهار التعليق'),
                  ),
                  const PopupMenuItem(
                    value: 'hidden',
                    child: Text('إخفاء التعليق'),
                  ),
                  const PopupMenuItem(
                    value: 'removed',
                    child: Text('وضع علامة محذوف'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'حذف نهائي',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _likesList() {
    if (likesError != null) {
      return _EmptyModeration(
        title: 'يلزم تحديث قاعدة البيانات',
        message:
            'لتفعيل قائمة الإعجابات وأسماء أصحابها وبريدهم، نفّذ الملف '
            'supabase/migrations/20261208_admin_list_property_likes.sql '
            'في Supabase SQL Editor ثم أعد المحاولة.',
        action: TextButton(
          onPressed: _load,
          child: const Text('إعادة المحاولة'),
        ),
      );
    }
    if (likes.isEmpty) {
      return const _EmptyModeration(
        title: 'لا توجد إعجابات بعد',
        message:
            'ستظهر هنا أسماء أصحاب الإعجابات وبريدهم والمنشور الذي أعجبوا به.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: likes.length,
        itemBuilder: (_, index) {
          final item = likes[index];
          final email = item.userEmail?.trim();
          final timestamp = item.createdAt == null
              ? 'وقت غير متوفر'
              : DateFormat('yyyy/MM/dd – HH:mm')
                    .format(item.createdAt!.toLocal());
          return Card(
            child: ListTile(
              isThreeLine: true,
              leading: const Icon(Icons.favorite, color: Colors.redAccent),
              title: Text(item.userName),
              subtitle: Text(
                '${item.propertyTitle}\n${email == null || email.isEmpty ? 'البريد غير متوفر (حساب زائر)' : email}\n$timestamp',
              ),
            ),
          );
        },
      ),
    );
  }

  String _commentStatusLabel(String status) => switch (status) {
    'hidden' => 'مخفي',
    'removed' => 'محذوف',
    _ => 'ظاهر',
  };
}

class _EmptyModeration extends StatelessWidget {
  const _EmptyModeration({
    required this.title,
    required this.message,
    this.action,
  });
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.rate_review_outlined,
            size: 48,
            color: moderationTeal,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          ?action,
        ],
      ),
    ),
  );
}
