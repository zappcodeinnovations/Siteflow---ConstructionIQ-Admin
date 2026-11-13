class JobSheet {
  final int id;
  final String source;
  final String sheetNo;
  final String status;
  final String statusLabel;
  final String jobNo;
  final String jobReference;
  final String projectName;
  final String clientName;
  final String operative;
  final String operativeCode;
  final String form;
  final String location;
  final String comments;
  final String materialCost;
  final String charge;
  final String globalDetailApiUrl;
  final String created;
  final String submitted;
  final String lastUpdated;
  final String formHtmlUrl;
  final String viewFormInBrowserUrl;
  final String rejectionReason;
  final String reviewedBy;
  final String reviewed;
  final int resubmissionCount;
  final String qaStatus;
  final String qaStatusLabel;
  final String qaNotes;
  final String qaCheckedBy;
  final String qaChecked;
  // QA results: for a weekly Daywork report, the week's daily diaries;
  // for a single job sheet, its own result (1 or 0).
  final int? operativeId;
  final int qaPassedCount;
  final int qaFailedCount;
  final int qaPendingCount;
  final Map<String, dynamic> rawFields;
  final Map<String, dynamic> payload;
  final String material;
  final List<Map<String, dynamic>> materialsUsed;

  JobSheet({
    required this.id,
    required this.source,
    required this.sheetNo,
    required this.status,
    required this.statusLabel,
    required this.jobNo,
    required this.jobReference,
    required this.projectName,
    required this.clientName,
    required this.operative,
    required this.operativeCode,
    required this.form,
    required this.location,
    required this.comments,
    required this.materialCost,
    required this.charge,
    required this.globalDetailApiUrl,
    required this.created,
    required this.submitted,
    required this.lastUpdated,
    required this.formHtmlUrl,
    required this.viewFormInBrowserUrl,
    required this.rejectionReason,
    required this.reviewedBy,
    required this.reviewed,
    required this.resubmissionCount,
    required this.qaStatus,
    required this.qaStatusLabel,
    required this.qaNotes,
    required this.qaCheckedBy,
    required this.qaChecked,
    this.operativeId,
    this.qaPassedCount = 0,
    this.qaFailedCount = 0,
    this.qaPendingCount = 0,
    this.rawFields = const {},
    this.payload = const {},
    this.material = '',
    this.materialsUsed = const [],
  });

  // Reviewable from mobile (approve / reject / request rectification) only
  // for Library-Form-based submissions (Daily Diary and other "Without Job
  // Sheet" forms) that are currently awaiting review - matches what
  // MyApprovalDecisionAPIView accepts server-side.
  bool get isReviewable => source == 'user_form' && status == 'submitted';

  factory JobSheet.fromJson(Map<String, dynamic> json) {
    return JobSheet(
      id: json['id'] ?? 0,
      source: json['source']?.toString() ?? '',
      sheetNo: json['sheet_no'] ?? '',
      status: json['status'] ?? 'Unknown',
      statusLabel: json['status_label'] ?? 'Unknown',
      jobNo: json['job_no'] ?? '',
      jobReference: json['job_reference'] ?? '',
      projectName: json['project_name'] ?? '',
      clientName: json['client_name'] ?? '',
      operative: json['operative'] ?? '',
      operativeCode: json['operative_code'] ?? '',
      form: json['form'] ?? '',
      location: json['location'] ?? '',
      comments: json['comments'] ?? '',
      materialCost: json['material_cost']?.toString() ?? '',
      charge: json['charge']?.toString() ?? '',
      globalDetailApiUrl: json['global_detail_api_url'] ?? '',
      created: json['created'] ?? '',
      submitted: json['submitted'] ?? '',
      lastUpdated: json['last_updated'] ?? '',
      formHtmlUrl: json['form_html_url'] ?? '',
      viewFormInBrowserUrl: json['view_form_in_browser_url'] ?? '',
      rejectionReason: json['rejection_reason']?.toString() ?? '',
      reviewedBy: json['reviewed_by']?.toString() ?? '',
      reviewed: json['reviewed']?.toString() ?? '',
      resubmissionCount: json['resubmission_count'] is int
          ? json['resubmission_count']
          : 0,
      qaStatus: json['qa_status']?.toString() ?? 'pending',
      qaStatusLabel: json['qa_status_label']?.toString() ?? 'Pending',
      qaNotes: json['qa_notes']?.toString() ?? '',
      qaCheckedBy: json['qa_checked_by']?.toString() ?? '',
      qaChecked: json['qa_checked']?.toString() ?? '',
      operativeId: int.tryParse('${json['operative_id'] ?? ''}'),
      qaPassedCount: int.tryParse('${json['qa_passed_count'] ?? 0}') ?? 0,
      qaFailedCount: int.tryParse('${json['qa_failed_count'] ?? 0}') ?? 0,
      qaPendingCount: int.tryParse('${json['qa_pending_count'] ?? 0}') ?? 0,
      rawFields:
          (json['raw_fields'] as Map?)?.cast<String, dynamic>() ?? const {},
      payload: (json['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
      material: json['material']?.toString() ?? '',
      materialsUsed:
          (json['materials_used'] as List?)
              ?.whereType<Map>()
              .map((item) => item.cast<String, dynamic>())
              .toList() ??
          const [],
    );
  }
}

class JobSheetResponse {
  final bool status;
  final String message;
  final int count;
  final int page;
  final int pageSize;
  final int totalPages;
  final Map<String, dynamic> filters;
  final Map<String, dynamic> filterOptions;
  final List<JobSheet> data;

  JobSheetResponse({
    required this.status,
    required this.message,
    required this.count,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    required this.filters,
    required this.filterOptions,
    required this.data,
  });

  factory JobSheetResponse.fromJson(Map<String, dynamic> json) {
    var dataList = json['data'] as List? ?? [];
    List<JobSheet> sheets = dataList.map((i) => JobSheet.fromJson(i)).toList();

    return JobSheetResponse(
      status: json['status'] ?? false,
      message: json['message'] ?? '',
      count: json['count'] ?? 0,
      page: json['page'] ?? 1,
      pageSize: json['page_size'] ?? 20,
      totalPages: json['total_pages'] ?? 0,
      filters: json['filters'] ?? {},
      filterOptions: json['filter_options'] ?? {},
      data: sheets,
    );
  }
}
