import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'services.dart';

const moderationTeal = Color(0xff087f75);
const moderationInk = Color(0xff173b37);

class CommentModerationPage extends StatefulWidget {
  const CommentModerationPage({super.key});

  @override
  State<CommentModerationPage> createState() => _CommentModerationPageState();
}

class _CommentModerationPageState extends State<CommentModerationPage> {
  List<PropertyComment> comments = const [];
  List<CommentReport> reports = const [];
  List<Property> properties = const [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await Future.wait([
        fetchAdminComments(),
        fetchCommentReports(),
        fetchProperties(includeUnpublished: true),
      ]);
      comments = result[0] as List<PropertyComment>;
      reports = result[1] as List<CommentReport>;
      properties = result[2] as List<Property>;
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

  PropertyComment? commentById(String id) => comments
      .cast<PropertyComment?>()
      .firstWhere((comment) => comment?.id == id, orElse: () => null);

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
        content: const Text(
          'سيُحذف التعليق وبلاغاته نهائيًا. هل تريد المتابعة؟',
        ),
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

  Future<void> _setReportStatus(CommentReport report, String status) async {
    try {
      await updateReportStatus(report.id, status);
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
        title: const Text('إدارة التعليقات والبلاغات'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'التعليقات'),
            Tab(text: 'البلاغات'),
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
          : TabBarView(children: [_commentsList(), _reportsList()]),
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

  Widget _reportsList() {
    if (reports.isEmpty) {
      return const _EmptyModeration(
        title: 'لا توجد بلاغات',
        message: 'لا توجد بلاغات مسجلة على التعليقات حتى الآن.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: reports.length,
        itemBuilder: (_, index) {
          final report = reports[index];
          final comment = commentById(report.commentId);
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'بلاغ على: ${propertyTitle(comment?.propertyId ?? '')}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: moderationInk,
                          ),
                        ),
                      ),
                      _ReportStatusMenu(
                        report: report,
                        onSelected: (s) => _setReportStatus(report, s),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (comment != null)
                    Text(
                      'التعليق: ${comment.body}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 5),
                  Text('السبب: ${report.reason}'),
                ],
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

class _ReportStatusMenu extends StatelessWidget {
  const _ReportStatusMenu({required this.report, required this.onSelected});
  final CommentReport report;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    onSelected: onSelected,
    child: Chip(
      label: Text(switch (report.status) {
        'reviewed' => 'تمت المراجعة',
        'dismissed' => 'مرفوض',
        'actioned' => 'تم اتخاذ إجراء',
        _ => 'مفتوح',
      }),
      avatar: const Icon(Icons.flag_outlined, size: 18),
    ),
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'open', child: Text('مفتوح')),
      PopupMenuItem(value: 'reviewed', child: Text('تمت المراجعة')),
      PopupMenuItem(value: 'dismissed', child: Text('رفض البلاغ')),
      PopupMenuItem(value: 'actioned', child: Text('تم اتخاذ إجراء')),
    ],
  );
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
