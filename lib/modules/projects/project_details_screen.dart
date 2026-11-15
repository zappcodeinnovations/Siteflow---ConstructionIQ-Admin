import 'package:flutter/material.dart';
import 'package:iconly/iconly.dart';
import 'tabs/specifications_tab.dart';
import 'tabs/project_setup_tab.dart';
import 'tabs/tasks_tab.dart';
import 'tabs/job_sheets_tab.dart';
import 'tabs/drawings_tab.dart';
import 'tabs/approvals_tab.dart';
import 'tabs/hse_tab.dart';
import 'tabs/incidents_tab.dart';
import 'tabs/snags_tab.dart';
import 'tabs/inspections_tab.dart';
import 'tabs/site_manager_tab.dart';
import 'tabs/project_template_tab.dart';
import 'tabs/materials_tab.dart';
import 'widgets/create_task_dialog.dart';
import 'widgets/schedule_jobs_dialog.dart';
import '../../models/project_model.dart';
import '../../models/project_all_in_one_model.dart';
import 'project_controller.dart';
import 'tabs/docs_files_tab.dart';
import '../../core/widgets/background_stripes_painter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/auth_service.dart';

class ProjectDetailsScreen extends StatefulWidget {
  final Project project;
  final String? initialTab;

  /// The snag / inspection id to open inside [initialTab] (notification tap).
  final int? focusRecordId;

  const ProjectDetailsScreen({
    super.key,
    required this.project,
    this.initialTab,
    this.focusRecordId,
  });

  @override
  State<ProjectDetailsScreen> createState() => _ProjectDetailsScreenState();
}

class _ProjectDetailsScreenState extends State<ProjectDetailsScreen> {
  final ProjectController _controller = ProjectController();
  ProjectAllInOneModel? _allInOneData;
  bool _isLoading = true;
  String? _errorMessage;

  bool _canViewTasks = false;
  bool _canCreateTasks = false;
  bool _canViewJobSheets = false;
  bool _canViewApprovals = false;
  bool _canEditProject = false;
  bool _canManageGeofence = false;

  @override
  void initState() {
    super.initState();
    _loadAccessAndData();
  }

  Future<void> _loadAccessAndData() async {
    final access = await Future.wait([
      AuthService.can('tasks'),
      AuthService.can('tasks', action: 'create'),
      AuthService.can('job_sheets'),
      AuthService.can('approvals'),
      AuthService.can('projects', action: 'edit'),
      AuthService.can('project_geofence_toggle', action: 'edit'),
    ]);
    if (!mounted) return;
    setState(() {
      _canViewTasks = access[0];
      _canCreateTasks = access[1];
      _canViewJobSheets = access[2];
      _canViewApprovals = access[3];
      _canEditProject = access[4];
      _canManageGeofence = access[5];
    });
    await _fetchData();
  }

  Future<void> _showCreateTaskDialog() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => CreateTaskDialog(projectId: widget.project.id),
    );
    if (created == true) {
      await _fetchData();
    }
  }

  Future<void> _showScheduleJobsDialog() async {
    final scheduled = await showDialog<bool>(
      context: context,
      builder: (_) => ScheduleJobsDialog(projectId: widget.project.id),
    );
    if (scheduled == true) {
      await _fetchData();
    }
  }

  Future<void> _fetchData() async {
    final data = await _controller.fetchAllInOneProjectDetails(
      widget.project.id,
    );
    if (mounted) {
      setState(() {
        _allInOneData = data;
        _isLoading = false;
        _errorMessage = _controller.errorMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Custom Palette based on theme mode
    final bgColor = isDark ? AppTheme.darkBackground : const Color(0xFFF8FAFC);
    final appBarBg = isDark ? AppTheme.darkSurface : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F2C4A);
    final textSecondary = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final projectNameDisplay = widget.project.code.isNotEmpty
        ? '${widget.project.code} - ${widget.project.name}'
        : widget.project.name;
    final clientName = widget.project.client?.name ?? '';
    final tabs = <String>[
      if (_canViewTasks) 'Tasks',
      if (_canViewJobSheets) 'Job Sheets',
      if (_canViewApprovals) 'Approvals',
      'HS&E',
      'Incidents',
      'Snags',
      'Inspections',
      'Drawings',
      'Locations',
      'Specifications',
      'Project Template',
      'Materials',
      'Docs & Files',
      'Project Admin',
    ];
    final tabViews = <Widget>[
      if (_canViewTasks)
        TasksTab(tasks: _allInOneData?.tasks ?? [], onChanged: _fetchData),
      if (_canViewJobSheets)
        JobSheetsTab(
          jobSheets: _allInOneData?.jobSheets ?? [],
          filterOptions: _allInOneData?.jobSheetsFilterOptions ?? {},
        ),
      if (_canViewApprovals)
        ApprovalsTab(
          projectId: widget.project.id,
          rawBlocks:
              _allInOneData
                      ?.projectSetup?['dropdown_options']?['available_blocks']
                  as List?,
          drawings: _allInOneData?.drawings,
          onChanged: _fetchData,
        ),
      HseTab(projectId: widget.project.id),
      IncidentsTab(projectId: widget.project.id),
      SnagsTab(
        projectId: widget.project.id,
        focusSnagId: widget.initialTab == 'Snags' ? widget.focusRecordId : null,
      ),
      InspectionsTab(
        projectId: widget.project.id,
        focusInspectionId:
            widget.initialTab == 'Inspections' ? widget.focusRecordId : null,
      ),
      DrawingsTab(
        projectId: widget.project.id,
        onChanged: _fetchData,
        rawBlocks:
            _allInOneData
                    ?.projectSetup?['dropdown_options']?['available_blocks']
                as List?,
        drawings: _allInOneData?.drawings,
      ),
      // Matches the web admin portal: a single "Locations" tab backed by
      // the site_manager view/block-level hierarchy - there is no separate
      // "Site Manager" tab on web. (This used to be listed twice here,
      // rendering the exact same SiteManagerTab widget under two
      // differently-labelled tabs.)
      SiteManagerTab(
        projectId: widget.project.id,
        rawBlocks:
            _allInOneData
                    ?.projectSetup?['dropdown_options']?['available_blocks']
                as List?,
        drawings: _allInOneData?.drawings,
        onChanged: _fetchData,
      ),
      SpecificationsTab(projectId: widget.project.id),
      ProjectTemplateTab(projectId: widget.project.id),
      MaterialsTab(projectId: widget.project.id),
      DocsFilesTab(
        projectId: widget.project.id,
        folders: _allInOneData?.docsFolders ?? [],
        files: _allInOneData?.docsFiles ?? [],
        onChanged: _fetchData,
      ),
      ProjectSetupTab(
        projectId: widget.project.id,
        projectSetup: _allInOneData?.projectSetup,
        canEdit: _canEditProject,
        canManageGeofence: _canManageGeofence,
      ),
    ];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: appBarBg,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              projectNameDisplay,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                fontFamily: 'Inter',
                height: 1.2,
              ),
            ),
            if (clientName.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                clientName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ],
        ),
        actions: _canCreateTasks
            ? [
                if (MediaQuery.of(context).size.width > 600) ...[
                  Center(
                    child: Text(
                      "Site Manager",
                      style: TextStyle(
                        color: isDark
                            ? Colors.grey.shade300
                            : Colors.grey.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Center(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D6EFD),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _showCreateTaskDialog,
                      label: const Text(
                        "Create Task",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      icon: const Icon(
                        IconlyLight.arrow_down_2,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Center(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _showScheduleJobsDialog,
                      label: const Text("Schedule Jobs"),
                      icon: const Icon(IconlyLight.calendar, size: 18),
                    ),
                  ),
                  const SizedBox(width: 24),
                ] else ...[
                  IconButton(
                    icon: const Icon(IconlyLight.plus),
                    onPressed: _showCreateTaskDialog,
                    color: const Color(0xFF0D6EFD),
                  ),
                  IconButton(
                    icon: const Icon(IconlyLight.calendar),
                    onPressed: _showScheduleJobsDialog,
                    tooltip: "Schedule Jobs",
                  ),
                ],
              ]
            : null,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: BackgroundStripesPainter(isDark: isDark),
            ),
          ),
          _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF0D6EFD)),
                )
              : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 40,
                          color: isDark ? Colors.white54 : Colors.grey,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          "Couldn't load this project",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _isLoading = true;
                              _errorMessage = null;
                            });
                            _fetchData();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _allInOneData == null
              ? const Center(child: Text("No data found"))
              : DefaultTabController(
                  length: tabs.length,
                  initialIndex: () {
                    final requested = widget.initialTab?.trim().toLowerCase();
                    final index = tabs.indexWhere(
                      (tab) => tab.toLowerCase() == requested,
                    );
                    return index < 0 ? 0 : index;
                  }(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tab Bar Area
                      Container(
                        color: isDark ? AppTheme.darkSurface : Colors.white,
                        child: TabBar(
                          isScrollable: true,
                          indicatorColor: isDark
                              ? Colors.white
                              : const Color(0xFF0D6EFD),
                          indicatorWeight: 3,
                          labelColor: isDark
                              ? Colors.white
                              : const Color(0xFF0D6EFD),
                          unselectedLabelColor: isDark
                              ? Colors.white70
                              : Colors.grey.shade600,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                          ),
                          tabs: tabs.map((tab) => Tab(text: tab)).toList(),
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: isDark ? Colors.white12 : Colors.grey.shade300,
                      ),

                      // Content Area
                      Expanded(child: TabBarView(children: tabViews)),
                    ],
                  ),
                ),
        ],
      ),
    );
  }
}
