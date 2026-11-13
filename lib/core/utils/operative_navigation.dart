import 'package:flutter/material.dart';

import '../../modules/drawer_pages/job_sheet_screen.dart';
import '../../modules/drawer_pages/timesheet_screen.dart';
import '../routes/app_routes.dart';

/// Opens one operative's Clock-In report: the Timesheets screen filtered to
/// that operative over the last 30 days. Used wherever an operative's name
/// is shown (dashboard attendance, job sheets) so tapping the name goes
/// straight to their attendance. Same "timesheets" permission as the menu.
void openOperativeClockInReport(BuildContext context, int? operatorId) {
  if (operatorId == null || operatorId <= 0) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PermissionGate(
        menuKey: 'timesheets',
        child: TimesheetScreen(initialOperatorId: operatorId),
      ),
    ),
  );
}


/// Opens one task's job sheets (Task -> Job Sheets workflow).
void openTaskJobSheets(BuildContext context, int? taskId, {String title = ''}) {
  if (taskId == null || taskId <= 0) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PermissionGate(
        menuKey: 'job_sheets',
        child: JobSheetScreen(
          title: title.isNotEmpty ? title : 'Task Job Sheets',
          initialJobId: taskId,
        ),
      ),
    ),
  );
}
