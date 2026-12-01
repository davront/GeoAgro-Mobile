import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../core/utils/date_utils.dart' as app_date;
import '../../../../data/model/task/task_models.dart';
import 'section_ui.dart';
import 'task_status_chip.dart';

/// Row of the inset-grouped task list. [borderRadius] rounds the first/last
/// row so consecutive rows read as one block.
class TaskCardWidget extends StatelessWidget {
  final TaskListItem task;
  final VoidCallback onTap;
  final BorderRadius borderRadius;

  const TaskCardWidget({
    super.key,
    required this.task,
    required this.onTap,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final deadline = task.deadline;
    return Material(
      color: c.surfaceVariant,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          // Левый край — как у GroupedRow на карточке задачи (без .r).
          padding:
              EdgeInsets.fromLTRB(AppSpacing.cardPadding, 14.r, 10.r, 14.r),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineSmall(context)
                          .copyWith(color: c.textPrimary),
                    ),
                    SizedBox(height: 6.r),
                    Wrap(
                      spacing: 12.r,
                      runSpacing: 4.r,
                      children: [
                        TaskStatusChip(status: task.status),
                        if (task.isOverdue) const TaskOverdueChip(),
                      ],
                    ),
                    SizedBox(height: 6.r),
                    Wrap(
                      spacing: 12.r,
                      runSpacing: 4.r,
                      children: [
                        if (deadline != null)
                          _Meta(
                            icon: Icons.schedule_rounded,
                            text: app_date.DateUtils.formatDateTime(
                                deadline.toLocal()),
                            color: task.isOverdue
                                ? c.statusRejectedText
                                : c.textTertiary,
                            bold: task.isOverdue,
                          ),
                        if (task.assigner != null)
                          _Meta(
                            icon: Icons.person_outline_rounded,
                            text: task.assigner!.displayName,
                            color: c.textTertiary,
                          ),
                        if (task.district != null)
                          _Meta(
                            icon: Icons.place_outlined,
                            text: task.district!.name,
                            color: c.textTertiary,
                          ),
                        if (task.hasPlantation)
                          _Meta(
                            icon: Icons.forest_outlined,
                            text: AppStrings.plantationNo(task.plantationId),
                            color: c.textTertiary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: 4.r),
              Icon(Icons.chevron_right_rounded,
                  size: 22.r, color: c.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool bold;

  const _Meta({
    required this.icon,
    required this.text,
    required this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // По размеру текста (с ts), не .r: рядом с подписью не мельчит.
          Icon(icon,
              size: MediaQuery.textScalerOf(context).scale(15), color: color),
          SizedBox(width: 4.r),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption(context).copyWith(
                color: color,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                fontFeatures: tabular,
              ),
            ),
          ),
        ],
      );
}
