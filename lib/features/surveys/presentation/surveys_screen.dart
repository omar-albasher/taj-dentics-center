import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/app_error_handler.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../courses/data/courses_repository.dart';
import '../data/surveys_repository.dart';
import '../domain/survey_model.dart';

class SurveysScreen extends ConsumerStatefulWidget {
  const SurveysScreen({super.key});

  @override
  ConsumerState<SurveysScreen> createState() => _SurveysScreenState();
}

class _SurveysScreenState extends ConsumerState<SurveysScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Padding(
        padding: EdgeInsets.all(Responsive.spacing(context, 24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'الاستبيانات',
                  style: TextStyle(
                    fontSize: Responsive.fontSize(context, 28),
                    fontWeight: FontWeight.w900,
                    color: AppColors.gold,
                    fontFamily: 'Cairo',
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => _showAddTemplateDialog(context),
                  icon: const Icon(Icons.add),
                  label: const Text('استبيان جديد',
                      style: TextStyle(fontFamily: 'Cairo')),
                ),
              ],
            ),
            SizedBox(height: Responsive.spacing(context, 16)),
            TabBar(
              controller: _tabController,
              labelColor: AppColors.gold,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.gold,
              labelStyle: const TextStyle(
                  fontFamily: 'Cairo', fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'القوالب'),
                Tab(text: 'الردود'),
                Tab(text: 'الإحصائيات'),
              ],
            ),
            SizedBox(height: Responsive.spacing(context, 16)),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _TemplatesTab(),
                  _ResponsesTab(),
                  _StatsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTemplateDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _AddTemplateDialog(
        onAdded: () => ref.invalidate(surveyTemplatesProvider),
      ),
    );
  }
}

// ─── Templates Tab ───
class _TemplatesTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templatesAsync = ref.watch(surveyTemplatesProvider);

    return templatesAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: AppColors.gold)),
      error: (e, _) => Center(
        child: Text(
          AppErrorHandler.friendlyMessage(e),
          style: const TextStyle(color: AppColors.error, fontFamily: 'Cairo'),
        ),
      ),
      data: (templates) {
        if (templates.isEmpty) {
          return Center(
            child: Text(
              'لا توجد استبيانات — أنشئ استبياناً جديداً',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontFamily: 'Cairo',
                fontSize: Responsive.fontSize(context, 16),
              ),
            ),
          );
        }

        return ListView.separated(
          itemCount: templates.length,
          separatorBuilder: (_, __) =>
              SizedBox(height: Responsive.spacing(context, 8)),
          itemBuilder: (context, index) {
            final t = templates[index];
            return Container(
              padding: EdgeInsets.all(Responsive.spacing(context, 16)),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: t.isActive
                      ? AppColors.gold.withValues(alpha: 0.3)
                      : AppColors.divider,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.assignment_outlined,
                        color: AppColors.gold),
                  ),
                  SizedBox(width: Responsive.spacing(context, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          style: TextStyle(
                            fontSize: Responsive.fontSize(context, 15),
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _InfoBadge(
                              icon: Icons.help_outline,
                              label: '${t.questions.length} سؤال',
                              color: AppColors.textSecondary,
                            ),
                            _InfoBadge(
                              icon: _targetIcon(t.targetType),
                              label: t.targetSummary,
                              color: AppColors.gold,
                            ),
                            _InfoBadge(
                              icon: t.isPeriodic
                                  ? Icons.repeat
                                  : Icons.touch_app_outlined,
                              label: t.scheduleSummary,
                              color: t.isPeriodic
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                            ),
                          ],
                        ),
                        if (t.parsedQuestions.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _TemplateQuestionsPreview(
                            questions: t.parsedQuestions,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    children: [
                      Switch(
                        value: t.isActive,
                        onChanged: (v) async {
                          await ref
                              .read(surveysRepositoryProvider)
                              .toggleTemplate(t.id, v);
                          ref.invalidate(surveyTemplatesProvider);
                        },
                        activeThumbColor: AppColors.gold,
                      ),
                      ElevatedButton(
                        onPressed: () =>
                            _showDispatchDialog(context, ref, t),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          textStyle: const TextStyle(fontSize: 11),
                        ),
                        child: const Text(
                          'إرسال الآن',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  IconData _targetIcon(SurveyTargetType type) {
    switch (type) {
      case SurveyTargetType.all:
        return Icons.groups_outlined;
      case SurveyTargetType.course:
        return Icons.menu_book_outlined;
      case SurveyTargetType.cohort:
        return Icons.class_outlined;
    }
  }

  void _showDispatchDialog(
    BuildContext context,
    WidgetRef ref,
    SurveyTemplate template,
  ) {
    showDialog<void>(
      context: context,
      builder: (_) => _DispatchSurveyDialog(
        template: template,
        onDispatched: (count) {
          ref.invalidate(surveyDispatchesProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'تم إرسال الاستبيان إلى $count متدرب ✓',
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
              backgroundColor: AppColors.success,
            ),
          );
        },
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TemplateQuestionsPreview extends StatefulWidget {
  final List<SurveyQuestion> questions;
  final bool showAllInitially;

  const _TemplateQuestionsPreview({
    required this.questions,
    this.showAllInitially = false,
  });

  @override
  State<_TemplateQuestionsPreview> createState() =>
      _TemplateQuestionsPreviewState();
}

class _TemplateQuestionsPreviewState extends State<_TemplateQuestionsPreview> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.showAllInitially;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();

    const collapsedLimit = 2;
    final hasOverflow = widget.questions.length > collapsedLimit;
    final visibleQuestions = (_expanded || !hasOverflow)
        ? widget.questions
        : widget.questions.take(collapsedLimit).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...visibleQuestions.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final q = entry.value;
            final typeLabel = q.type == 'rating' ? 'تقييم' : 'نص';
            final text = q.text.isNotEmpty ? q.text : q.id;
            return Padding(
              padding: EdgeInsets.only(
                bottom: idx < visibleQuestions.length ? 4 : 0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      '$idx. $text',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    typeLabel,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }),
          if (hasOverflow && !widget.showAllInitially) ...[
            const SizedBox(height: 4),
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(
                _expanded
                    ? 'إخفاء الأسئلة'
                    : 'عرض باقي الأسئلة (+${widget.questions.length - collapsedLimit})',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.gold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Responses Tab ───
enum _ResponseFilter { all, answered, pending }

class _ResponsesTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_ResponsesTab> createState() => _ResponsesTabState();
}

class _ResponsesTabState extends ConsumerState<_ResponsesTab> {
  _ResponseFilter _statusFilter = _ResponseFilter.all;
  String? _templateFilterId;

  @override
  Widget build(BuildContext context) {
    final dispatchesAsync = ref.watch(surveyDispatchesProvider);

    return dispatchesAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: AppColors.gold)),
      error: (e, _) => Center(
        child: Text(
          AppErrorHandler.friendlyMessage(e),
          style: const TextStyle(color: AppColors.error, fontFamily: 'Cairo'),
        ),
      ),
      data: (dispatches) {
        if (dispatches.isEmpty) {
          return Center(
            child: Text(
              'لا توجد ردود بعد',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontFamily: 'Cairo',
                fontSize: Responsive.fontSize(context, 16),
              ),
            ),
          );
        }

        final templateOptions = <String, String>{};
        for (final d in dispatches) {
          if (d.templateId.isNotEmpty) {
            templateOptions[d.templateId] = d.templateTitle.isNotEmpty
                ? d.templateTitle
                : 'استبيان';
          }
        }

        final filtered = dispatches.where((d) {
          if (_statusFilter == _ResponseFilter.answered && !d.isAnswered) {
            return false;
          }
          if (_statusFilter == _ResponseFilter.pending && d.isAnswered) {
            return false;
          }
          if (_templateFilterId != null &&
              d.templateId != _templateFilterId) {
            return false;
          }
          return true;
        }).toList();

        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text('الكل (${dispatches.length})',
                            style: const TextStyle(fontFamily: 'Cairo')),
                        selected: _statusFilter == _ResponseFilter.all,
                        onSelected: (_) =>
                            setState(() => _statusFilter = _ResponseFilter.all),
                      ),
                      ChoiceChip(
                        label: const Text('تمت الإجابة',
                            style: TextStyle(fontFamily: 'Cairo')),
                        selected: _statusFilter == _ResponseFilter.answered,
                        onSelected: (_) => setState(
                            () => _statusFilter = _ResponseFilter.answered),
                      ),
                      ChoiceChip(
                        label: const Text('بانتظار الرد',
                            style: TextStyle(fontFamily: 'Cairo')),
                        selected: _statusFilter == _ResponseFilter.pending,
                        onSelected: (_) => setState(
                            () => _statusFilter = _ResponseFilter.pending),
                      ),
                    ],
                  ),
                ),
                if (templateOptions.length > 1)
                  SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String?>(
                      initialValue: templateOptions.containsKey(_templateFilterId)
                          ? _templateFilterId
                          : null,
                      isExpanded: true,
                      dropdownColor: AppColors.cardBg,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontFamily: 'Cairo',
                        fontSize: 12,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppColors.divider),
                        ),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('جميع الاستبيانات'),
                        ),
                        ...templateOptions.entries.map(
                          (e) => DropdownMenuItem<String?>(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _templateFilterId = v),
                    ),
                  ),
              ],
            ),
            SizedBox(height: Responsive.spacing(context, 12)),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد نتائج مطابقة للفلتر الحالي',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontFamily: 'Cairo',
                          fontSize: Responsive.fontSize(context, 14),
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          SizedBox(height: Responsive.spacing(context, 8)),
                      itemBuilder: (context, index) {
                        return _ResponseCard(dispatch: filtered[index]);
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ResponseCard extends StatelessWidget {
  final SurveyDispatch dispatch;

  const _ResponseCard({required this.dispatch});

  @override
  Widget build(BuildContext context) {
    final hasAnswer = dispatch.isAnswered;
    final courseAndCohort = [
      if (dispatch.courseName.trim().isNotEmpty) dispatch.courseName.trim(),
      if (dispatch.cohortName.trim().isNotEmpty) dispatch.cohortName.trim(),
    ].join(' — ');
    final timestampStr =
        AppFormatters.dateTime.format(dispatch.displayTimestamp);
    final details = dispatch.responseDetails;

    return Container(
      padding: EdgeInsets.all(Responsive.spacing(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasAnswer
              ? AppColors.success.withValues(alpha: 0.3)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dispatch.traineeName.isNotEmpty
                          ? dispatch.traineeName
                          : 'متدرب',
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, 15),
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (courseAndCohort.isNotEmpty)
                      Text(
                        courseAndCohort,
                        style: TextStyle(
                          fontSize: Responsive.fontSize(context, 12),
                          color: AppColors.gold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '${dispatch.templateTitle.isNotEmpty ? '${dispatch.templateTitle} • ' : ''}'
                      '${hasAnswer ? 'تاريخ الإجابة: ' : 'تاريخ الإرسال: '}'
                      '$timestampStr',
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, 11),
                        color: AppColors.textSecondary,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (hasAnswer ? AppColors.success : AppColors.warning)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  hasAnswer ? 'تمت الإجابة' : 'بانتظار الرد',
                  style: TextStyle(
                    color: hasAnswer ? AppColors.success : AppColors.warning,
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (hasAnswer) ...[
            SizedBox(height: Responsive.spacing(context, 12)),
            const Divider(color: AppColors.divider),
            SizedBox(height: Responsive.spacing(context, 8)),
            if (details.isEmpty)
              const Text(
                'تمت الإجابة دون حقول مسجلة',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontFamily: 'Cairo',
                  fontSize: 13,
                ),
              )
            else
              ...details.asMap().entries.map((entry) {
                final i = entry.key;
                final detail = entry.value;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: Responsive.spacing(context, 8),
                  ),
                  child: _AnswerDetailRow(index: i + 1, detail: detail),
                );
              }),
          ],
        ],
      ),
    );
  }
}

class _AnswerDetailRow extends StatelessWidget {
  final int index;
  final SurveyAnswerDetail detail;

  const _AnswerDetailRow({required this.index, required this.detail});

  @override
  Widget build(BuildContext context) {
    final rating = detail.ratingValue;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$index. ${detail.questionText}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          if (rating != null)
            Row(
              children: [
                ...List.generate(5, (starIndex) {
                  final filled = (starIndex + 1) <= rating;
                  return Icon(
                    filled ? Icons.star : Icons.star_border,
                    size: 18,
                    color: filled ? AppColors.gold : AppColors.textSecondary,
                  );
                }),
                const SizedBox(width: 8),
                Text(
                  '$rating / 5',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            )
          else
            Text(
              detail.displayValue,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Stats Tab ───
class _StatsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dispatchesAsync = ref.watch(surveyDispatchesProvider);

    return dispatchesAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: AppColors.gold)),
      error: (e, _) => Center(
        child: Text(
          AppErrorHandler.friendlyMessage(e),
          style: const TextStyle(color: AppColors.error, fontFamily: 'Cairo'),
        ),
      ),
      data: (dispatches) {
        final total = dispatches.length;
        final answered = dispatches.where((d) => d.isAnswered).length;
        final pending = total - answered;
        final rate = total > 0 ? (answered / total * 100) : 0.0;

        final ratings = dispatches
            .map((d) => d.averageRating)
            .whereType<double>()
            .where((r) => r > 0)
            .toList();
        final avgRating = ratings.isNotEmpty
            ? ratings.reduce((a, b) => a + b) / ratings.length
            : 0.0;

        return SingleChildScrollView(
          child: Column(
            children: [
              Row(
                children: [
                  _StatCard(
                    label: 'إجمالي الاستبيانات',
                    value: '$total',
                    icon: Icons.assignment,
                    color: AppColors.gold,
                  ),
                  SizedBox(width: Responsive.spacing(context, 12)),
                  _StatCard(
                    label: 'تمت الإجابة',
                    value: '$answered',
                    icon: Icons.check_circle,
                    color: AppColors.success,
                  ),
                  SizedBox(width: Responsive.spacing(context, 12)),
                  _StatCard(
                    label: 'بانتظار الرد',
                    value: '$pending',
                    icon: Icons.hourglass_empty,
                    color: AppColors.warning,
                  ),
                ],
              ),
              SizedBox(height: Responsive.spacing(context, 16)),
              Row(
                children: [
                  _StatCard(
                    label: 'نسبة الاستجابة',
                    value: '${rate.toStringAsFixed(0)}%',
                    icon: Icons.percent,
                    color: AppColors.gold,
                  ),
                  SizedBox(width: Responsive.spacing(context, 12)),
                  _StatCard(
                    label: 'متوسط التقييم',
                    value: avgRating > 0
                        ? '${avgRating.toStringAsFixed(1)} / 5'
                        : 'لا يوجد',
                    icon: Icons.star,
                    color: AppColors.warning,
                  ),
                ],
              ),
              SizedBox(height: Responsive.spacing(context, 16)),
              Container(
                padding: EdgeInsets.all(Responsive.spacing(context, 20)),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'نسبة الاستجابة',
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, 16),
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: Responsive.spacing(context, 12)),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: rate / 100,
                        backgroundColor: AppColors.divider,
                        valueColor: AlwaysStoppedAnimation(
                          rate >= 75
                              ? AppColors.success
                              : rate >= 50
                                  ? AppColors.warning
                                  : AppColors.error,
                        ),
                        minHeight: 12,
                      ),
                    ),
                    SizedBox(height: Responsive.spacing(context, 8)),
                    Text(
                      '$answered من $total متدرب أجابوا',
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, 13),
                        color: AppColors.textSecondary,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(Responsive.spacing(context, 16)),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            SizedBox(height: Responsive.spacing(context, 8)),
            Text(
              value,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, 22),
                fontWeight: FontWeight.w900,
                color: color,
                fontFamily: 'Cairo',
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, 12),
                color: AppColors.textSecondary,
                fontFamily: 'Cairo',
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared Target Selector ───
class _SurveyTargetSelector extends ConsumerWidget {
  final SurveyTargetType targetType;
  final String? selectedCourseId;
  final String? selectedCohortId;
  final ValueChanged<SurveyTargetType> onTargetTypeChanged;
  final ValueChanged<String?> onCourseChanged;
  final ValueChanged<String?> onCohortChanged;

  const _SurveyTargetSelector({
    required this.targetType,
    required this.selectedCourseId,
    required this.selectedCohortId,
    required this.onTargetTypeChanged,
    required this.onCourseChanged,
    required this.onCohortChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coursesAsync = ref.watch(coursesProvider);
    final cohortsAsync = ref.watch(allActiveCohortsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'الفئة المستهدفة',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.gold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SurveyTargetType.values.map((type) {
            return ChoiceChip(
              label: Text(
                type.label,
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 12),
              ),
              selected: targetType == type,
              onSelected: (_) => onTargetTypeChanged(type),
            );
          }).toList(),
        ),
        if (targetType == SurveyTargetType.course) ...[
          const SizedBox(height: 10),
          coursesAsync.when(
            loading: () => const LinearProgressIndicator(color: AppColors.gold),
            error: (e, _) => Text(
              AppErrorHandler.friendlyMessage(e),
              style: const TextStyle(color: AppColors.error, fontFamily: 'Cairo'),
            ),
            data: (courses) {
              if (courses.isEmpty) {
                return const Text(
                  'لا توجد دورات متاحة حالياً',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                    fontSize: 12,
                  ),
                );
              }
              final validId = courses.any((c) => c.id == selectedCourseId)
                  ? selectedCourseId
                  : null;
              return DropdownButtonFormField<String>(
                initialValue: validId,
                isExpanded: true,
                dropdownColor: AppColors.cardBg,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontFamily: 'Cairo',
                ),
                decoration: InputDecoration(
                  labelText: 'اختر الدورة المستهدفة *',
                  labelStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                ),
                items: courses
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: onCourseChanged,
              );
            },
          ),
        ],
        if (targetType == SurveyTargetType.cohort) ...[
          const SizedBox(height: 10),
          cohortsAsync.when(
            loading: () => const LinearProgressIndicator(color: AppColors.gold),
            error: (e, _) => Text(
              AppErrorHandler.friendlyMessage(e),
              style: const TextStyle(color: AppColors.error, fontFamily: 'Cairo'),
            ),
            data: (cohorts) {
              if (cohorts.isEmpty) {
                return const Text(
                  'لا توجد أفواج نشطة حالياً',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                    fontSize: 12,
                  ),
                );
              }
              final validId = cohorts.any((c) => c['id'] == selectedCohortId)
                  ? selectedCohortId
                  : null;
              return DropdownButtonFormField<String>(
                initialValue: validId,
                isExpanded: true,
                dropdownColor: AppColors.cardBg,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontFamily: 'Cairo',
                ),
                decoration: InputDecoration(
                  labelText: 'اختر الفوج المستهدف *',
                  labelStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                ),
                items: cohorts.map((c) {
                  final cohortName = c['name']?.toString() ?? '';
                  final courseName = c['course_name']?.toString() ?? '';
                  final label = courseName.isNotEmpty
                      ? '$courseName — $cohortName'
                      : cohortName;
                  return DropdownMenuItem(
                    value: c['id']?.toString() ?? '',
                    child: Text(label, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: onCohortChanged,
              );
            },
          ),
        ],
      ],
    );
  }
}

// ─── Dispatch Confirmation / Target Override Dialog ───
class _DispatchSurveyDialog extends ConsumerStatefulWidget {
  final SurveyTemplate template;
  final void Function(int count) onDispatched;

  const _DispatchSurveyDialog({
    required this.template,
    required this.onDispatched,
  });

  @override
  ConsumerState<_DispatchSurveyDialog> createState() =>
      _DispatchSurveyDialogState();
}

class _DispatchSurveyDialogState extends ConsumerState<_DispatchSurveyDialog> {
  late SurveyTargetType _targetType;
  String? _selectedCourseId;
  String? _selectedCohortId;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _targetType = widget.template.targetType;
    _selectedCourseId = widget.template.targetCourseId;
    _selectedCohortId = widget.template.targetCohortId;
  }

  Future<void> _dispatch() async {
    if (_targetType == SurveyTargetType.course &&
        (_selectedCourseId == null || _selectedCourseId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار الدورة المستهدفة'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (_targetType == SurveyTargetType.cohort &&
        (_selectedCohortId == null || _selectedCohortId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار الفوج المستهدف'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      final count = await ref.read(surveysRepositoryProvider).dispatchSurvey(
            templateId: widget.template.id,
            targetType: _targetType,
            targetCourseId: _selectedCourseId,
            targetCohortId: _selectedCohortId,
          );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onDispatched(count);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppErrorHandler.friendlyMessage(e)),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
        child: Padding(
          padding: EdgeInsets.all(Responsive.spacing(context, 24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.send_outlined, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'إرسال: ${widget.template.title}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.template.parsedQuestions.isNotEmpty) ...[
                        const Text(
                          'محتوى الاستبيان',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _TemplateQuestionsPreview(
                          questions: widget.template.parsedQuestions,
                          showAllInitially: true,
                        ),
                        const SizedBox(height: 12),
                      ],
                      _SurveyTargetSelector(
                        targetType: _targetType,
                        selectedCourseId: _selectedCourseId,
                        selectedCohortId: _selectedCohortId,
                        onTargetTypeChanged: (type) => setState(() {
                          _targetType = type;
                        }),
                        onCourseChanged: (id) =>
                            setState(() => _selectedCourseId = id),
                        onCohortChanged: (id) =>
                            setState(() => _selectedCohortId = id),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _sending ? null : () => Navigator.pop(context),
                      child: const Text('إلغاء',
                          style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _sending ? null : _dispatch,
                      child: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : const Text('تأكيد الإرسال',
                              style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Add Template Dialog ───
class _QuestionDraft {
  final String id;
  final TextEditingController controller;
  String type = 'rating';

  _QuestionDraft({
    required this.id,
  }) : controller = TextEditingController();

  void dispose() => controller.dispose();
}

class _AddTemplateDialog extends ConsumerStatefulWidget {
  final VoidCallback onAdded;
  const _AddTemplateDialog({required this.onAdded});

  @override
  ConsumerState<_AddTemplateDialog> createState() => _AddTemplateDialogState();
}

class _AddTemplateDialogState extends ConsumerState<_AddTemplateDialog> {
  final _titleCtrl = TextEditingController();
  final _triggerCtrl = TextEditingController(text: '3');
  final List<_QuestionDraft> _questions = [];
  SurveyTargetType _targetType = SurveyTargetType.all;
  String? _selectedCourseId;
  String? _selectedCohortId;
  bool _periodicEnabled = false;
  int _nextQuestionCounter = 1;
  bool _loading = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _triggerCtrl.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  void _addQuestion() {
    setState(() {
      _questions.add(_QuestionDraft(id: 'q${_nextQuestionCounter++}'));
    });
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || _questions.isEmpty) {
      _showError('يرجى إدخال العنوان وسؤال واحد على الأقل');
      return;
    }
    if (_questions.any((q) => q.controller.text.trim().isEmpty)) {
      _showError('يرجى كتابة نص كل سؤال أو حذف الحقول الفارغة');
      return;
    }
    if (_targetType == SurveyTargetType.course &&
        (_selectedCourseId == null || _selectedCourseId!.isEmpty)) {
      _showError('يرجى اختيار الدورة المستهدفة');
      return;
    }
    if (_targetType == SurveyTargetType.cohort &&
        (_selectedCohortId == null || _selectedCohortId!.isEmpty)) {
      _showError('يرجى اختيار الفوج المستهدف');
      return;
    }

    int? triggerAfterSessions;
    if (_periodicEnabled) {
      final parsed = int.tryParse(_triggerCtrl.text.trim());
      if (parsed == null || parsed <= 0) {
        _showError('يرجى إدخال عدد جلسات صحيح أكبر من صفر');
        return;
      }
      triggerAfterSessions = parsed;
    }

    final payloadQuestions = _questions.asMap().entries.map((entry) {
      final index = entry.key;
      final q = entry.value;
      return {
        'id': 'q${index + 1}',
        'text': q.controller.text.trim(),
        'type': q.type,
        'required': true,
      };
    }).toList();

    setState(() => _loading = true);
    try {
      await ref.read(surveysRepositoryProvider).addTemplate(
            title: title,
            questions: payloadQuestions,
            triggerAfterSessions: triggerAfterSessions,
            targetType: _targetType,
            targetCourseId: _selectedCourseId,
            targetCohortId: _selectedCohortId,
          );

      if (!mounted) return;
      Navigator.pop(context);
      widget.onAdded();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إنشاء الاستبيان بنجاح ✓'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError(AppErrorHandler.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
        child: Padding(
          padding: EdgeInsets.all(Responsive.spacing(context, 24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.assignment_add, color: AppColors.gold),
                  SizedBox(width: Responsive.spacing(context, 8)),
                  Text(
                    'استبيان جديد',
                    style: TextStyle(
                      fontSize: Responsive.fontSize(context, 18),
                      fontWeight: FontWeight.w700,
                      color: AppColors.gold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close,
                        color: AppColors.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(color: AppColors.divider),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: Responsive.spacing(context, 10)),
                      TextField(
                        controller: _titleCtrl,
                        style: const TextStyle(color: AppColors.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'عنوان الاستبيان *',
                          labelStyle: const TextStyle(
                            color: AppColors.textSecondary,
                            fontFamily: 'Cairo',
                          ),
                          prefixIcon:
                              const Icon(Icons.title, color: AppColors.gold),
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.divider),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.divider),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: AppColors.gold, width: 2),
                          ),
                        ),
                      ),
                      SizedBox(height: Responsive.spacing(context, 12)),
                      _SurveyTargetSelector(
                        targetType: _targetType,
                        selectedCourseId: _selectedCourseId,
                        selectedCohortId: _selectedCohortId,
                        onTargetTypeChanged: (type) => setState(() {
                          _targetType = type;
                        }),
                        onCourseChanged: (id) =>
                            setState(() => _selectedCourseId = id),
                        onCohortChanged: (id) =>
                            setState(() => _selectedCohortId = id),
                      ),
                      SizedBox(height: Responsive.spacing(context, 8)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'إرسال تلقائي دوري حسب الجلسات',
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'عند الإيقاف يُرسل الاستبيان يدوياً فقط متى شئت',
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: _periodicEnabled,
                                  activeThumbColor: AppColors.gold,
                                  onChanged: (v) =>
                                      setState(() => _periodicEnabled = v),
                                ),
                              ],
                            ),
                            if (_periodicEnabled) ...[
                              const SizedBox(height: 8),
                              TextField(
                                controller: _triggerCtrl,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(
                                    color: AppColors.textPrimary),
                                decoration: InputDecoration(
                                  isDense: true,
                                  labelText: 'يُرسل تلقائياً كل كم جلسة؟',
                                  labelStyle: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontFamily: 'Cairo',
                                  ),
                                  prefixIcon: const Icon(Icons.repeat,
                                      color: AppColors.gold),
                                  filled: true,
                                  fillColor: AppColors.cardBg,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                        color: AppColors.divider),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(height: Responsive.spacing(context, 10)),
                      Row(
                        children: [
                          Text(
                            'الأسئلة',
                            style: TextStyle(
                              fontSize: Responsive.fontSize(context, 14),
                              fontWeight: FontWeight.w700,
                              color: AppColors.gold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _addQuestion,
                            icon: const Icon(Icons.add,
                                color: AppColors.gold, size: 18),
                            label: const Text(
                              'إضافة سؤال',
                              style: TextStyle(
                                color: AppColors.gold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_questions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'أضف سؤالاً واحداً على الأقل',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontFamily: 'Cairo',
                                fontSize: Responsive.fontSize(context, 13),
                              ),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _questions.length,
                          separatorBuilder: (_, __) => SizedBox(
                              height: Responsive.spacing(context, 8)),
                          itemBuilder: (context, index) {
                            final q = _questions[index];
                            return Row(
                              key: ValueKey(q.id),
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: q.controller,
                                    style: const TextStyle(
                                        color: AppColors.textPrimary),
                                    decoration: InputDecoration(
                                      hintText: 'نص السؤال ${index + 1}',
                                      hintStyle: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontFamily: 'Cairo',
                                      ),
                                      filled: true,
                                      fillColor: AppColors.surface,
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                            color: AppColors.divider),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                            color: AppColors.divider),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        borderSide: const BorderSide(
                                          color: AppColors.gold,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                    width: Responsive.spacing(context, 8)),
                                DropdownButton<String>(
                                  value: q.type,
                                  dropdownColor: AppColors.cardBg,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontFamily: 'Cairo',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'rating',
                                      child: Text('تقييم'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'text',
                                      child: Text('نص'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() => q.type = v);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: AppColors.error),
                                  onPressed: () => setState(() {
                                    final removed = _questions.removeAt(index);
                                    removed.dispose();
                                  }),
                                ),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: Responsive.spacing(context, 12)),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: const BorderSide(color: AppColors.divider),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('إلغاء',
                          style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  ),
                  SizedBox(width: Responsive.spacing(context, 12)),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.black,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('إنشاء',
                              style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
