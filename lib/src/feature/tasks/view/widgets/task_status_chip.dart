import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../data/model/task/task_status.dart';

/// Цвет точки статуса: текстовые варианты, чтобы точка держала 3:1.
Color taskStatusColor(BuildContext context, TaskStatus status) {
  final c = context.colors;
  switch (status) {
    case TaskStatus.newTask:
      return c.statusRecheckText;
    case TaskStatus.inProgress:
      return c.statusPendingText;
    case TaskStatus.done:
      return c.statusReviewText;
    case TaskStatus.accepted:
      return c.statusApprovedText;
    case TaskStatus.rejected:
      return c.statusRejectedText;
  }
}

/// Status dot + label. When the task leaves the executor (done/accepted)
/// the dot becomes a check.
class TaskStatusChip extends StatelessWidget {
  final TaskStatus status;

  const TaskStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.normal),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, if (current != null) current],
        ),
        child: _DotLabel(
          key: ValueKey(status),
          label: status.label,
          color: taskStatusColor(context, status),
          checked: !status.isActive,
        ),
      );
}

class TaskOverdueChip extends StatelessWidget {
  const TaskOverdueChip({super.key});

  @override
  Widget build(BuildContext context) => _DotLabel(
        label: AppStrings.taskOverdue,
        color: context.colors.statusRejectedText,
      );
}

/// Цвет — на точке; текст нейтральный ради контраста.
class _DotLabel extends StatelessWidget {
  final String label;
  final Color color;
  final bool checked;

  const _DotLabel({
    super.key,
    required this.label,
    required this.color,
    this.checked = false,
  });

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          checked
              ? Icon(Icons.check_circle_rounded, size: 15.r, color: color)
              : Container(
                  width: 8.r,
                  height: 8.r,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
          SizedBox(width: 6.r),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall(context)
                  .copyWith(color: context.colors.textSecondary),
            ),
          ),
        ],
      );
}
